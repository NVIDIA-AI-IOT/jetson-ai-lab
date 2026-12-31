#!/usr/bin/env bash
# ssh-pqc-cutover.sh (generic v1.0) - serve port 22 from the /opt/openssh
# PQC binary (10.6p2), then flip KEX to ML-KEM-first, keeping host keys and
# drop-ins untouched.
#
# Why: the side-by-side /opt build (openssh-pqc.service on :2222) proved
# mlkem768x25519-sha256; this script promotes the SAME binary onto the
# production :22 listener without breaking any client (workstation, older
# 9.6p1 board clients, tunnel clients). Three traps it exists to avoid:
#   1. The /opt binary's compiled-in default host keys live under
#      /opt/openssh/etc/ - swapping the binary without an explicit HostKey
#      drop-in changes :22's host keys and breaks known_hosts fleet-wide.
#      The drop-in below points at the STOCK /etc/ssh host keys instead.
#   2. A KEX line naming mlkem768x25519-sha256 aborts stock 9.6 `sshd -t`,
#      so flipping KEX before the ExecStartPre override lands would fail
#      ssh.service on the next restart. Hence --phase-a (binary swap,
#      KEX untouched) strictly before --phase-b (KEX flip), each gated by
#      /opt/openssh/sbin/sshd -t.
#   3. Ubuntu 24.04 uses socket activation: ssh.socket owns :22 and passes
#      the listener fd to sshd. The /opt build has no systemd support, so it
#      ignores the inherited fd and binds itself -> "Address already in use"
#      -> exit 255 -> "Start request repeated too quickly" -> :22 dark
#      (observed on a leaf node, 2026-12-31; rollback restored it).
#      Phase A therefore disables ssh.socket (keeping ssh.service enabled
#      for reboot) before the restart; rollback re-enables it at boot.
#   4. The vendor unit is Type=notify; a non-systemd sshd never sends
#      READY=1, so the override sets Type=simple (sshd -D runs in the
#      foreground, which is what simple expects).
#
# Sequencing per node (one node at a time; KillMode=process keeps live
# sessions alive across the restart):
#   sudo bash ssh-pqc-cutover.sh --phase-a
#   # verify banner / host keys / board-to-board from a workstation client,
#   # then:
#   sudo bash ssh-pqc-cutover.sh --phase-b
#
# Rollback restores the KEX backup FIRST, then drops the override (order
# matters: stock ExecStartPre aborts on an mlkem KEX line).
#
# Usage (root, on a Jetson-class SBC with /opt/openssh installed):
#   sudo bash ssh-pqc-cutover.sh --status    # read-only posture
#   sudo bash ssh-pqc-cutover.sh --dry-run   # show planned changes
#   sudo bash ssh-pqc-cutover.sh --phase-a
#   sudo bash ssh-pqc-cutover.sh --phase-b
#   sudo bash ssh-pqc-cutover.sh --rollback
set -euo pipefail

SYS_SSHD_CFG=/etc/ssh/sshd_config
DROPIN_DIR=/etc/ssh/sshd_config.d
HOSTKEY_DROPIN=$DROPIN_DIR/97-pqc-hostkeys.conf
OVERRIDE=/etc/systemd/system/ssh.service.d/pqc-override.conf
OPT_SSHD=/opt/openssh/sbin/sshd
KEX_BAK_SUFFIX=.bak-pqc-cutover
KEX_PREFERRED="mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org,diffie-hellman-group-exchange-sha256"

MODE="${1:---status}"

die() {
  echo "ERROR: $*" >&2; exit 1
}
need_root() { [ "$(id -u)" -eq 0 ] || die "must run as root (sudo)"; }

# Refuse on anything that is not a node with the /opt stack (an admin
# workstation has no /opt/openssh and no systemd - the script may be
# present there for inventory, not execution).
need_node() {
  [ -x "$OPT_SSHD" ] || die "$OPT_SSHD missing - not a node with the /opt PQC stack (run on the target Jetson)"
  command -v systemctl >/dev/null 2>&1 || die "systemd required"
}

# The file whose KexAlgorithms pin wins first-obtained-value semantics is
# the lexically first drop-in that sets the keyword (same rule sshd uses).
find_kex_conf() {
  grep -l '^KexAlgorithms ' "$DROPIN_DIR"/*.conf 2>/dev/null | sort | head -1 || true
}

# HostKey drop-in must only reference keys that EXIST: a node that retired
# its RSA/ECDSA host key files would fail `sshd -t` on a static three-line
# drop-in. Always return 0: the last iteration's failed `[ -f ]` test would
# otherwise make the function (and, under set -e, the whole script) exit
# silently on nodes missing the last key type.
hostkey_lines() {
  local t
  for t in ed25519 rsa ecdsa; do
    if [ -f "/etc/ssh/ssh_host_${t}_key" ]; then
      echo "HostKey /etc/ssh/ssh_host_${t}_key"
    fi
  done
  return 0
}

write_hostkey_dropin() {
  local want
  want="$(hostkey_lines)"
  [ -n "$want" ] || die "no stock /etc/ssh/ssh_host_* keys found - refusing"
  if [ -f "$HOSTKEY_DROPIN" ]; then
    if [ "$(cat "$HOSTKEY_DROPIN")" = "$want" ]; then
      echo "hostkey drop-in already correct: $HOSTKEY_DROPIN"
      return 0
    fi
    die "$HOSTKEY_DROPIN exists with different content - inspect before rerunning"
  fi
  printf '%s\n' "$want" >"$HOSTKEY_DROPIN"
  echo "wrote $HOSTKEY_DROPIN:"
  echo "$want"
}

write_override() {
  if [ -f "$OVERRIDE" ]; then
    if grep -q "$OPT_SSHD -D -f $SYS_SSHD_CFG" "$OVERRIDE"; then
      echo "override already present: $OVERRIDE"
      return 0
    fi
    die "$OVERRIDE exists with different content - inspect before rerunning"
  fi
  mkdir -p "$(dirname "$OVERRIDE")"
  # Empty ExecStartPre=/ExecStart= reset the vendor unit's stock entries
  # (stock ExecStartPre would abort on an mlkem KEX line). Type=simple
  # overrides the vendor Type=notify: the /opt sshd has no systemd support
  # and never sends READY=1, so notify would time out at 90s.
  printf '[Service]\nType=simple\nExecStartPre=\nExecStartPre=%s -t -f %s\nExecStart=\nExecStart=%s -D -f %s\n' \
    "$OPT_SSHD" "$SYS_SSHD_CFG" "$OPT_SSHD" "$SYS_SSHD_CFG" >"$OVERRIDE"
  echo "wrote $OVERRIDE"
}

# ssh.socket (socket activation) holds :22 on Ubuntu 24.04 and passes the
# listener fd to sshd - the /opt binary cannot use it and would fail to
# bind. Record the socket's prior state so rollback can restore the boot
# posture, then disable it (ssh.service must be enabled first so a reboot
# still brings SSH up).
disable_socket_activation() {
  local state_dir=/var/lib/ssh-pqc-cutover prev
  if ! systemctl cat ssh.socket >/dev/null 2>&1; then
    echo "no ssh.socket unit - nothing to disable"
    return 0
  fi
  prev="$(systemctl is-enabled ssh.socket 2>/dev/null || echo unknown)"
  mkdir -p "$state_dir"
  echo "$prev" >"$state_dir/socket.state"
  if [ "$prev" = enabled ] || systemctl is-active --quiet ssh.socket; then
    systemctl is-enabled --quiet ssh || systemctl enable ssh
    systemctl disable --now ssh.socket
    echo "disabled ssh.socket (held :22; prior state '$prev' recorded in $state_dir/socket.state)"
  else
    echo "ssh.socket already disabled (state recorded: $prev)"
  fi
}

# Re-enable ssh.socket at BOOT ONLY if phase A disabled it. enable-without
# --now avoids a runtime bind conflict with the running sshd; at the next
# boot the socket binds first and stock sshd inherits the fd, restoring the
# original posture.
restore_socket_boot_state() {
  local state=/var/lib/ssh-pqc-cutover/socket.state
  if [ -f "$state" ] && grep -q '^enabled$' "$state"; then
    systemctl enable ssh.socket && echo "re-enabled ssh.socket at boot (enable-only, per recorded pre-cutover state)"
  fi
}

gate() { "$OPT_SSHD" -t -f "$SYS_SSHD_CFG" && echo "sshd -t gate: OK"; }

restart_ssh() {
  systemctl daemon-reload
  systemctl restart ssh
  systemctl is-active --quiet ssh || die "ssh.service not active after restart"
  sleep 1
  grep -qE ':22[[:space:]]' < <(ss -tln 2>/dev/null) || die "ssh.service active but nothing listening on :22"
  echo "ssh.service: active, :22 listening"
  systemctl show -p ExecStart --value ssh | head -1
}

do_status() {
  echo "== stack =="
  /opt/openssh/bin/ssh -V 2>&1 || echo "(no /opt stack on this host)"
  echo "== ssh.service =="
  systemctl is-active ssh 2>/dev/null || echo "(no systemd/ssh unit on this host)"
  systemctl show -p ExecStart --value ssh 2>/dev/null | head -1 || true
  echo "== drop-ins (lexical order = first-obtained-value order) =="
  ls "$DROPIN_DIR"/*.conf 2>/dev/null || true
  echo "== KexAlgorithms pin =="
  grep -H '^KexAlgorithms ' "$DROPIN_DIR"/*.conf 2>/dev/null || echo "(none)"
  echo "== cutover artifacts =="
  echo "hostkey drop-in: $([ -f "$HOSTKEY_DROPIN" ] && echo present || echo absent)"
  echo "systemd override: $([ -f "$OVERRIDE" ] && echo present || echo absent)"
  local kex_conf bak
  kex_conf="$(find_kex_conf)"
  if [ -n "$kex_conf" ]; then
    bak="${kex_conf}${KEX_BAK_SUFFIX}"
    echo "kex conf: $kex_conf (backup: $([ -f "$bak" ] && echo present || echo absent))"
  fi
  echo "== stock host keys (must stay the :22 identity) =="
  ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub 2>/dev/null || true
  echo "== effective config (root only) =="
  if [ "$(id -u)" -eq 0 ]; then
    "$OPT_SSHD" -T -f "$SYS_SSHD_CFG" | grep -iE '^(passwordauthentication|authenticationmethods|kexalgorithms|hostkeyalgorithms) '
  else
    echo "(re-run with sudo for sshd -T)"
  fi
}

do_dry_run() {
  echo "phase A would:"
  echo "  1. back up KEX conf (first time only): \$(find_kex_conf)$KEX_BAK_SUFFIX"
  echo "  2. write $HOSTKEY_DROPIN with: $(hostkey_lines | tr '\n' ' ')"
  echo "  3. gate: $OPT_SSHD -t -f $SYS_SSHD_CFG"
  echo "  4. write $OVERRIDE (Type=simple; ExecStart -> $OPT_SSHD -D -f $SYS_SSHD_CFG)"
  echo "  5. disable ssh.socket (it holds :22; /opt sshd cannot inherit its fd)"
  echo "  6. daemon-reload + restart ssh, then verify :22 is listening (KillMode=process: live sessions survive)"
  echo "phase B would (only after phase A is verified):"
  echo "  1. set KexAlgorithms in \$(find_kex_conf) to:"
  echo "     $KEX_PREFERRED"
  echo "  2. gate: $OPT_SSHD -t -f $SYS_SSHD_CFG"
  echo "  3. restart ssh"
  echo "rollback would: restore KEX backup, remove override, daemon-reload, restart ssh"
}

do_phase_a() {
  need_root
  need_node
  local kex_conf bak
  kex_conf="$(find_kex_conf)"
  [ -n "$kex_conf" ] || die "no drop-in sets KexAlgorithms - inspect $DROPIN_DIR first"
  bak="${kex_conf}${KEX_BAK_SUFFIX}"
  if [ ! -f "$bak" ]; then
    cp -p "$kex_conf" "$bak"
    echo "backed up $kex_conf -> $bak"
  else
    echo "backup exists (keeping pre-cutover state): $bak"
  fi
  write_hostkey_dropin
  gate
  write_override
  disable_socket_activation
  restart_ssh
  echo "PHASE_A_OK - verify from a workstation client (banner OpenSSH_10.6, zero host-key warnings, board-to-board BatchMode) before --phase-b"
}

do_phase_b() {
  need_root
  need_node
  [ -f "$OVERRIDE" ] || die "override missing - run --phase-a first (flipping KEX with stock ExecStartPre aborts ssh.service)"
  local kex_conf bak
  kex_conf="$(find_kex_conf)"
  [ -n "$kex_conf" ] || die "no drop-in sets KexAlgorithms - inspect $DROPIN_DIR first"
  bak="${kex_conf}${KEX_BAK_SUFFIX}"
  [ -f "$bak" ] || die "no KEX backup at $bak - cannot guarantee rollback; run --phase-a first"
  if grep -q '^KexAlgorithms mlkem768x25519-sha256' "$kex_conf"; then
    echo "KEX already ML-KEM-first: $kex_conf"
  else
    sed -i "s|^KexAlgorithms .*|KexAlgorithms $KEX_PREFERRED|" "$kex_conf"
    echo "flipped KEX in $kex_conf:"
    grep '^KexAlgorithms ' "$kex_conf"
  fi
  gate
  restart_ssh
  echo "PHASE_B_OK - verify mlkem768x25519-sha256 from a workstation client; board-to-board should still negotiate sntrup761 (9.6p1 clients)"
}

do_rollback() {
  need_root
  need_node
  local kex_conf bak pre_rollback=""
  kex_conf="$(find_kex_conf)"

  # Refuse when removing the override would strand the stock daemon: the
  # vendor ExecStartPre runs /usr/sbin/sshd -t, which rejects ML-KEM-only
  # KEX names. Phase B wrote that line into the lexically-first KEX
  # drop-in and backed it up in phase A (before any change). A hand-edit
  # may also have put an ML-KEM line in the MAIN config, for which no
  # backup exists - that must be fixed manually first.
  if grep -qsE '^KexAlgorithms .*mlkem' "$SYS_SSHD_CFG"; then
    die "refusing rollback: $SYS_SSHD_CFG still carries an ML-KEM KEX line and no backup covers the main config - restore that line to stock KEX manually, then re-run --rollback"
  fi
  if [ -n "$kex_conf" ] && grep -q '^KexAlgorithms mlkem768x25519-sha256' "$kex_conf"; then
    bak="${kex_conf}${KEX_BAK_SUFFIX}"
    [ -f "$bak" ] || die "refusing rollback: live KEX is ML-KEM-first in $kex_conf and no backup exists at $bak - removing the override now would leave /usr/sbin/sshd -t (vendor ExecStartPre) rejecting ssh.service and :22 dark. Recover the backup (or restore the KEX line manually), then re-run --rollback"
    # Preserve the pre-rollback live config: if the restored backup fails
    # validation below, the working state goes back on disk so no later
    # restart or reboot can pick up the invalid config.
    pre_rollback="$(mktemp)"
    cp -p "$kex_conf" "$pre_rollback"
    cp -p "$bak" "$kex_conf"
    echo "restored $kex_conf from $bak"
  else
    echo "KEX is already stock-compatible (no restore needed)"
  fi

  # Validate the (possibly restored) config with the STOCK binary BEFORE
  # removing the override: this is exactly what the vendor ExecStartPre
  # runs on the next restart. On failure the pre-rollback config is put
  # back on disk, the override is left in place, and the service keeps
  # running - :22 stays up and nothing invalid is left behind.
  if ! /usr/sbin/sshd -t -f "$SYS_SSHD_CFG"; then
    if [ -n "$pre_rollback" ] && [ -f "$pre_rollback" ]; then
      cp -p "$pre_rollback" "$kex_conf"
      rm -f "$pre_rollback"
    fi
    if [ -f "$OVERRIDE" ]; then
      die "stock /usr/sbin/sshd -t rejects the restored config (corrupt or foreign backup?) - reverted $kex_conf to its pre-rollback state and left $OVERRIDE in place so :22 keeps running; fix the backup, then re-run --rollback"
    fi
    die "stock /usr/sbin/sshd -t rejects the config - fix it before restarting ssh.service"
  fi
  [ -n "$pre_rollback" ] && rm -f "$pre_rollback"

  if [ -f "$OVERRIDE" ]; then
    rm -f "$OVERRIDE"
    echo "removed $OVERRIDE"
  else
    echo "no override to remove"
  fi
  if [ -f "$HOSTKEY_DROPIN" ]; then
    echo "NOTE: $HOSTKEY_DROPIN left in place (harmless with the stock binary; remove manually if desired)"
  fi
  restore_socket_boot_state
  restart_ssh
  echo "ROLLBACK_OK - :22 is served by the stock binary again"
}

case "$MODE" in
  --status) do_status ;;
  --dry-run) do_dry_run ;;
  --phase-a) do_phase_a ;;
  --phase-b) do_phase_b ;;
  --rollback) do_rollback ;;
  *) die "unknown mode: $MODE (use --status|--dry-run|--phase-a|--phase-b|--rollback)" ;;
esac
