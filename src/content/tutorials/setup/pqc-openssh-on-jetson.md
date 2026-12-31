---
title: "Post-Quantum SSH on NVIDIA Jetson: Deploy ML-KEM and ML-DSA Without Losing Remote Access"
description: "Build an isolated post-quantum OpenSSH stack on Jetson (OpenSSL 3.5 + OpenSSH 10.6 under /opt), verify it on a canary port before touching production, and optionally promote port 22 with rollback and ML-DSA hybrid host keys - with a verification gate at every step."
category: "Setup"
section: "Environment Setup"
order: 7
tags: ["setup", "ssh", "post-quantum", "ml-kem", "ml-dsa", "openssl", "openssh", "jetpack", "security"]
---
A step-by-step, gate-verified tutorial for building a post-quantum OpenSSH
stack on Jetson-class boards running Ubuntu 24.04 / JetPack, from a stock
`apt` baseline (`OpenSSH 9.6p1`, `OpenSSL 3.0.13`) to a side-by-side `/opt`
PQC stack (`OpenSSH 10.6p2`, `OpenSSL 3.5.0`) with a canary port `:2222`
lane, an optional `:22` promotion, and optional ML-DSA composite host keys.

Every step ends with a **verification gate** — do not proceed until it passes.

> **Version note.** The build examples below pin the exact versions of the
> combination that was validated end-to-end on three boards (2026-12-31).
> For a new deployment, first check the vulnerability records linked in
> §Version selection and build patched releases with the same steps.

## 1. What you will build

```
workstation client ──(OpenSSH 10.6)──┐
                                     ├──> Jetson :2222  canary lane
board client (9.6p1) ──(fallback)────┤      /opt/openssh, ML-KEM KEX,
                                     │      ML-DSA host key
                                     │
production sshd ──(later, optional)──┘
        :22 served by the SAME /opt binary,
        stock host keys preserved,
        9.6p1 clients fall back to sntrup761
```

The rollout is staged so you can stop after any step with a working system:

1. **Side-by-side install** — new OpenSSL 3.5 + OpenSSH 10.6p2 under
   `/opt`, untouched stock system. Nothing on `:22` changes.
2. **Canary daemon** — a second sshd on `:2222` with PQ key exchange.
   Verify everything there first.
3. **Optional promotion** — one audited script moves `:22` onto the new
   binary without changing host identities, with `--rollback`.
4. **Optional ML-DSA host keys** — hybrid post-quantum server signatures
   on the canary lane.

## 2. Understanding post-quantum SSH

Three independent axes — conflating them is the recurring mistake:

| Axis | Artifact | PQ after this tutorial |
|---|---|---|
| Transport (KEX) | `KexAlgorithms` | Yes — `mlkem768x25519-sha256` first; `sntrup761x25519-sha512{,@openssh.com}` fallback for 9.6p1 clients |
| Server identity (host key) | Host key files | `:2222` yes (`ssh-mldsa44-ed25519` composite); `:22` stays classical `ssh-ed25519` (preserved for identity continuity) |
| Client access (user keys) | `authorized_keys` | **No** — stays classical Ed25519 |

"PQK" in this tutorial means **PQ key exchange** (ML-KEM). PQ *host-key
signatures* (ML-DSA) are a separate axis. PQ *user-key auth* stays classical —
calling user keys "post-quantum" is wrong.

Three facts a verification gate can establish, and only these:

- **Availability** — the binary knows the algorithm: `openssl list …`,
  `ssh -Q key` / `ssh -Q kex`. Says nothing about what gets used.
- **Effective configuration** — the daemon would offer/accept it:
  `sshd -T -f <cfg>`. Says nothing about what was actually used.
- **Negotiated** — what the wire actually carried: client debug output at
  handshake time. The only fact that matters for the deployment.

Gates below label which of the three they prove.

### Version selection — two distinct lanes

**Lane A — tested combination (reproduce the validated deployment).**
OpenSSL 3.5.0 + OpenSSH 10.6p2 with the sha256s pinned below. This is the
exact combination verified end-to-end on three boards; when reproducing that
verification, do not substitute binaries — a changed build is new evidence,
not a reproduction.

- `openssl-3.5.0.tar.gz` sha256
  `344d0a79f1a9b08029b0744e2cc401a43f9c90acd1044d09a530b4885a8e9fc0`
- `openssh-10.6p2.tar.gz` sha256
  `9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b`

**Lane B — new installations (security-recommended).** Before building,
check the vulnerability records and pick patched releases; record their
sha256s in your own receipt:

- OpenSSL: https://openssl-library.org/news/vulnerabilities-3.5/ —
  3.5.0 has known vulnerabilities fixed in later 3.5.x patch releases.
  Build the latest 3.5.x.
- OpenSSH: https://www.openssh.org/releasenotes.html — 10.6p2 is the
  conservative minimum (default-on bare `ssh-mldsa44-ed25519`, PAM CVE fix).
  10.7p1/p2 (2026-12-28; the two tarballs are identical) add
  `ssh-mldsa87-p384`, make hybrid keys preferred by default, and change
  default orderings — document as optional, do not default to it.
- `10.0p2` is historical only (no ML-DSA at all); it survives as how this
  rollout started.

The recipe's invariants (RPATH isolation, `--prefix`, `/var/empty`,
`Type=simple`) are version-independent; only the version pins change.

## 3. Supported Jetson hardware and prerequisites

Validated on Jetson Orin-class boards whose userspace is **Ubuntu 24.04**
(the `OpenSSH 9.6p1` / `OpenSSL 3.0.13` baseline every gate below assumes).
One distinction matters: stock Jetson Linux r36.4 / JetPack 6.x ships an
**Ubuntu 22.04** rootfs (https://developer.nvidia.com/embedded/jetson-linux-r3640) —
the tested boards' userspace is 24.04, upgraded from that stock rootfs.
Starting from a stock JetPack 6.x installation, the baseline gate will fail
(22.04 ships OpenSSH 8.9p1 / OpenSSL 3.0.2 and its own socket-activation
details): either upgrade the userspace to 24.04 first (follow NVIDIA's
Jetson Linux documentation for your module) or treat every version pin
below as applying to the 24.04 baseline only — the build steps themselves
are userspace-agnostic. Verify before starting:

```bash
ssh <node> "grep PRETTY_NAME /etc/os-release"
```

The build steps are architecture-generic aarch64; other ARM64 boards work
the same way, with compile times that scale with core speed.

Build prerequisites (install once):

```bash
sudo apt-get install --no-install-recommends build-essential zlib1g-dev libfido2-dev libfido2-1 libpam0g-dev libedit-dev pkg-config curl ca-certificates
```

- **Never blanket-upgrade held packages.** JetPack's `nvidia-l4t-*` packages
  are version-locked to the driver ABI — hold them before any `apt upgrade`.
- Check the build tools one at a time (`command -v a b c` returns 0 if ANY
  is found — it lies when the set matters):

```bash
command -v gcc; command -v make; command -v curl; command -v sha256sum
```

- **Firewall baseline:** many hardened boards filter inbound traffic by
  default. An unbound-port probe timing out (`rc=124`) usually means
  filtering — verify the actual policy with `sudo iptables -L INPUT -n
  --line-numbers` before assuming any specific ruleset. Step 6 adds
  scoped allows.

### Operator safety requirements

- **Root commands as standalone single lines.** Multi-line pastes into a
  root shell get mangled (merged lines, corrupted characters). Every `sudo`
  command below is a single line on purpose.
- **Shellcheck + shfmt before every script handoff.** `bash -n`, bare
  `shellcheck`, `shfmt -d -i 2 -ci`.
- **Never add `/opt/openssl-3.5/lib` to `/etc/ld.so.conf.d/`.** RPATH
  isolation on both builds; verify with `ldd`.
- **Never block on background builds:** run long builds in the
  background, poll for artifacts.
- **Remote `nohup` needs `ssh -n` + `< /dev/null`:** without both the
  local call hangs until timeout while the remote build starts anyway —
  probe with `pgrep -f <marker>` next call instead of double-building.

**Worked example convention:** every command uses `<user>@<jetson-ip>` and
a workstation alias `<node>` so no example silently switches targets.
Substitute your board's user and address.

### Workstation client prerequisites

The verification steps (§7, §9) run an OpenSSH client on your workstation.
Two capabilities matter, each with a different minimum:

| Capability needed | Minimum client |
|---|---|
| ML-KEM KEX (`mlkem768x25519-sha256`) | OpenSSH 9.9+ (supported from 9.9; preferred default from 10.0) |
| ML-DSA host-key verification (`ssh-mldsa44-ed25519`) | OpenSSH 10.6+ |

Check what you have:

```bash
ssh -V
```

```bash
ssh -Q kex | grep mlkem && ssh -Q key | grep mldsa
```

If the workstation client predates 10.6, build the same release used in §5
on the workstation (identical configure/build/install shape — no systemd
unit needed) or install any package providing OpenSSH 10.6+. The client
and its helpers (`ssh-keygen`, `ssh-keyscan`) must come from the same
build, so pin one prefix and use it everywhere:

```bash
PQC_BIN=/opt/openssh/bin   # adjust to your installation prefix
```

Commands below that run workstation-side executables use `"$PQC_BIN/..."`.
Re-set this variable in any new shell.

## 4. Establishing a recovery path

Before touching anything: open a **second interactive SSH session** to the
target and leave it open across the whole build. `KillMode=process` keeps
live sessions alive across service restarts — this session is your escape
hatch and your trusted channel for §7.

### Baseline probe

```bash
ssh <node> "/usr/sbin/sshd -V 2>&1 | head -2"
```

(`openssh-server -V` is not an executable — package names are not
commands. Use `/usr/sbin/sshd -V` for the server, `ssh -V` for the
client.)

```bash
ssh <node> "ssh -V 2>&1 | head -1; openssl version"
```

```bash
ssh <node> "grep PRETTY_NAME /etc/os-release; uname -m"
```

```bash
ssh <node> "ls -d /opt/openssl-3.5 /opt/openssh 2>/dev/null || echo 'no /opt stack (expected on a fresh node)'"
```

```bash
ssh <node> "ss -tlnp | grep -E ':22 |:2222 '"
```

```bash
ssh <node> "sudo iptables -L INPUT -n --line-numbers | head -20"
```

```bash
ssh <node> "sudo dpkg -l | grep -cE 'openssh|openssl' && sudo apt-mark showhold | wc -l"
```

**Gate (baseline):** `sshd 9.6p1` + `ssh 9.6p1`, `openssl 3.0.13`,
Ubuntu 24.04 / aarch64, no `/opt` stack, `:22` listening, INPUT policy
visible, package holds counted, all four build tools present, second
session open.

## 5. Building isolated OpenSSL and OpenSSH

**Lane A — the frozen tested pins.** These build examples hardcode
version-specific sha256s and Configure lines from the verified combination.
Lane B: keep every command shape identical, substitute the patched versions
you selected above, and record their sha256s in your receipt.

### OpenSSL 3.5.0

Download, verify, extract:

```bash
ssh <node> "mkdir -p /tmp/pqc-build && cd /tmp/pqc-build && curl -LO https://www.openssl.org/source/openssl-3.5.0.tar.gz && echo '344d0a79f1a9b08029b0744e2cc401a43f9c90acd1044d09a530b4885a8e9fc0  openssl-3.5.0.tar.gz' | sha256sum -c - && tar xzf openssl-3.5.0.tar.gz"
```

Configure and build (exact lines from the verified combination;
`linux-aarch64`, shared, zlib, RPATH):

```bash
ssh <node> "cd /tmp/pqc-build/openssl-3.5.0 && ./Configure linux-aarch64 --prefix=/opt/openssl-3.5 --openssldir=/opt/openssl-3.5/ssl --libdir=lib shared zlib -Wl,-rpath,/opt/openssl-3.5/lib -Wl,--enable-new-dtags"
```

```bash
ssh <node> "cd /tmp/pqc-build/openssl-3.5.0 && make -j4"
```

~5 min on Orin performance cores; low-power boards take longer. Operator
installs (sudo is operator-only):

```bash
sudo make -C /tmp/pqc-build/openssl-3.5.0 install_sw install_ssldirs
```

CA trust: `install_ssldirs` may have created a real `certs` directory —
replace it with the symlink, do not nest inside it:

```bash
sudo rm -rf /opt/openssl-3.5/ssl/certs && sudo ln -s /etc/ssl/certs /opt/openssl-3.5/ssl/certs
```

```bash
sudo ln -sfn /etc/ssl/certs/ca-certificates.crt /opt/openssl-3.5/ssl/cert.pem
```

**Gate 1 (availability + library resolution):**

```bash
sudo ldd /opt/openssl-3.5/bin/openssl
```

`libssl.so.3` and `libcrypto.so.3` must resolve **ONLY** to
`/opt/openssl-3.5/lib`. Then both algorithm families:

```bash
/opt/openssl-3.5/bin/openssl list -kem-algorithms
```

Expect ML-KEM-512/768/1024, ML-DSA-44/65/87, SLH-DSA (16 variants).

```bash
/opt/openssl-3.5/bin/openssl list -signature-algorithms
```

Expect the ML-DSA and SLH-DSA signature families (ML-KEM says nothing about
signatures — both lists are required).

Filesystem check:

```bash
ls -ld /opt/openssl-3.5/ssl/certs && readlink /opt/openssl-3.5/ssl/certs && ls /opt/openssl-3.5/ssl/certs/ca-certificates.crt
```

`certs` must be a symlink to `/etc/ssl/certs` (not a directory containing a
nested link), and `cert.pem` must exist in `/opt/openssl-3.5/ssl/`.

### OpenSSH 10.6p2

Download and verify (unpacks to `openssh-10.6p2/` — no p1-directory quirk
like 10.0p2):

```bash
ssh <node> "cd /tmp/pqc-build && curl -LO https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.6p2.tar.gz && echo '9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b  openssh-10.6p2.tar.gz' | sha256sum -c - && tar xzf openssh-10.6p2.tar.gz"
```

Configure (exact line from the verified combination):

```bash
ssh <node> "cd /tmp/pqc-build/openssh-10.6p2 && ./configure --prefix=/opt/openssh --sysconfdir=/opt/openssh/etc --with-ssl-dir=/opt/openssl-3.5 --with-pam --with-libedit --with-security-key-builtin --with-privsep-path=/var/empty LDFLAGS='-Wl,-rpath,/opt/openssl-3.5/lib -Wl,--enable-new-dtags'"
```

```bash
ssh <node> "cd /tmp/pqc-build/openssh-10.6p2 && make -j4"
```

**Gate 2 (build-tree binaries — nothing is installed yet):**

```bash
ssh <node> "cd /tmp/pqc-build/openssh-10.6p2 && ldd ./ssh | grep -E 'libssl|libcrypto'"
```

Resolves ONLY to `/opt/openssl-3.5/lib`. Then the freshly built binaries:

```bash
ssh <node> "cd /tmp/pqc-build/openssh-10.6p2 && ./ssh -Q key | grep mldsa"
```

Expect `ssh-mldsa44-ed25519`.

```bash
ssh <node> "cd /tmp/pqc-build/openssh-10.6p2 && ./ssh -Q kex | grep -E 'mlkem|sntrup'"
```

Expect `mlkem768x25519-sha256` and `sntrup761x25519-sha512{,@openssh.com}`.

### Install to /opt

```bash
sudo make -C /tmp/pqc-build/openssh-10.6p2 install
```

`make install` auto-generates **missing** host key types in the compiled
sysconfdir (`/opt/openssh/etc`) via its own `ssh-keygen -A` step — with a
10.6+ binary that includes the ML-DSA key. Existing keys are skipped;
existing configs are only installed when absent (no clobber).

**Do NOT add** `ssh-keygen -A -f /opt/openssh/etc` — the `-f` form concatenates
SSHDIR twice (`/opt/openssh/etc/opt/openssh/etc/...` warning, harmless but
noisy). `make install` already did it. `ssh-keygen -A` writes ONLY the private
keys — no `.pub` for the ML-DSA type, so fingerprint reads use the private
file.

Prepare the privilege-separation directory (`--with-privsep-path=/var/empty`
requires it, mode 0755, root-owned):

```bash
sudo mkdir -p /var/empty && sudo chmod 0755 /var/empty
```

**Gate 3 (installed client, daemon, keys, privsep):**

```bash
/opt/openssh/bin/ssh -V && sudo ldd /opt/openssh/sbin/sshd | grep -E 'libssl|libcrypto'
```

`OpenSSH_10.6p2`; sshd's libraries resolve ONLY to `/opt/openssl-3.5/lib`.

```bash
sudo /opt/openssh/bin/ssh -Q key | grep mldsa
```

```bash
ls /opt/openssh/etc/ssh_host_*_key | wc -l
```

At least 4 private keys (rsa, ecdsa, ed25519, mldsa44-ed25519); the count
may be higher if `make install` created types the recipe didn't expect — a
static count of 3 would mean the 10.6 ML-DSA key is missing.

```bash
ls -ld /var/empty && sudo /opt/openssh/bin/ssh-keygen -lf /opt/openssh/etc/ssh_host_ed25519_key.pub
```

`/var/empty` exists, mode 0755, root-owned; the ed25519 host-key fingerprint
prints. Stock `/etc/ssh` and apt binaries untouched.

## 6. Deploying the parallel SSH service

Dedicated config `/opt/openssh/etc/sshd_config.pqc` — complete and
independently usable (this is the whole file):

```
# /opt/openssh/etc/sshd_config.pqc — canary PQC daemon (:2222)
Port 2222
ListenAddress 0.0.0.0
PidFile /run/openssh-pqc/sshd.pid
LogLevel VERBOSE

# Transport: PQ KEX first, sntrup761 fallback for 9.6p1 clients
KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com

# Access: publickey-only, classical Ed25519 user keys (the PQ user-key axis
# stays out of scope; see the three-axes table above)
PasswordAuthentication no
AuthenticationMethods publickey
PubkeyAuthentication yes
PermitRootLogin no

# Host keys: NO explicit HostKey lines — the default scan loads every key
# type present in /opt/openssh/etc (ed25519 now; ML-DSA appears in §9
# automatically once the 10.6+ binary generated it). An explicit HostKey
# list loads ONLY the named files — the per-config-shape difference that
# §9 documents.
```

Gate before restart:

```bash
sudo /opt/openssh/sbin/sshd -t -f /opt/openssh/etc/sshd_config.pqc
```

Dedicated systemd unit `/etc/systemd/system/openssh-pqc.service`:

```
[Unit]
Description=OpenSSH PQC test daemon
After=network.target

[Service]
Type=simple
ExecStart=/opt/openssh/sbin/sshd -D -f /opt/openssh/etc/sshd_config.pqc
RuntimeDirectory=openssh-pqc
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

**`Type=simple`, not `Type=notify`** — the build has no libsystemd notify
support; notify would fail at the 90s timeout. `RuntimeDirectory` owns
`/run/openssh-pqc/` (matches `PidFile` above).

```bash
sudo systemctl daemon-reload && sudo systemctl enable --now openssh-pqc
```

Firewall — add scoped INPUT ACCEPTs for tcp/2222 per LAN subnet (adjust
the list to your networks; RFC1918 example below):

```bash
sudo iptables -A INPUT -s 192.168.1.0/24 -p tcp --dport 2222 -j ACCEPT
```

```bash
sudo netfilter-persistent save
```

Persistence tooling varies (this recipe assumes `netfilter-persistent`; other
distros: `iptables-persistent` or firewalld/ufw — do not assume). IPv6:
the config above binds IPv4 only (`ListenAddress 0.0.0.0`), so no
`ip6tables` rules are needed; if you drop `ListenAddress`, add matching
`ip6tables` allows or the v6 path stays filtered.

**Gate 4 (effective configuration, intended process owns the listener):**

```bash
sudo systemctl is-active openssh-pqc
```

```bash
sudo ss -tlnp | grep ':2222'
```

The PID shown must belong to the `openssh-pqc` process (a stray process on
:2222 passes `systemctl is-active` — that is exactly why this check exists).

```bash
sudo /opt/openssh/sbin/sshd -T -f /opt/openssh/etc/sshd_config.pqc | grep -E '^(port|listenaddress|kexalgorithms|passwordauthentication|authenticationmethods|pubkeyauthentication|pidfile) '
```

Confirms effective config: port 2222, mlkem-first KEX, `password
authentication no`, `authenticationmethods publickey`, pidfile under
`/run/openssh-pqc/`.

## 7. Verifying identity and negotiated algorithms

The safe order is: read the fingerprint through the trusted existing
connection → pin → then connect with verification ON. Never disable
host-key verification to get a first connection.

**7a. Fingerprint via the trusted channel** (your open session / the
workstation alias over the already-pinned `:22` identity):

```bash
ssh <node> "sudo /opt/openssh/bin/ssh-keygen -lf /opt/openssh/etc/ssh_host_ed25519_key.pub"
```

**7b. Capture the wire key ONCE, for the key type you verified** — per
ssh-keyscan(1), scanned keys are unauthenticated data AND the default scan
requests every supported key type; appending an untyped capture would pin
keys you never verified, so restrict the scan to the type read in 7a
(Ed25519; §9's ML-DSA scan carries `-t ssh-mldsa44-ed25519` the same way):

```bash
KEYDIR=$(mktemp -d) && chmod 700 "$KEYDIR"
"$PQC_BIN/ssh-keyscan" -T 6 -t ed25519 -p 2222 <jetson-ip> > "$KEYDIR/ed25519.keys" && "$PQC_BIN/ssh-keygen" -lf "$KEYDIR/ed25519.keys"
```

The fingerprints from THIS capture must match the trusted-channel read
(7a). They do not match, or the capture file is missing: stop, re-read 7a.

**7c. Pin the verified capture** (backup first; append exactly the file you
fingerprinted, then remove the private temp dir):

```bash
cp ~/.ssh/known_hosts ~/.ssh/known_hosts.bak-$(date +%Y%m%d) && cat "$KEYDIR/ed25519.keys" >> ~/.ssh/known_hosts && rm -rf "$KEYDIR"
```

**7d. Connect with verification on.** Use the pinned workstation client
(stock `ssh` may predate the needed capabilities — see §3):

```bash
"$PQC_BIN/ssh" -v -p 2222 -o BatchMode=yes -o StrictHostKeyChecking=yes <user>@<jetson-ip> 'echo AUTH_OK; hostname'
```

Expect `AUTH_OK` + hostname, zero known_hosts warnings, and in the verbose
output the **negotiated** KEX (`kex: algorithm: mlkem768x25519-sha256`).
Add `-o KexAlgorithms=mlkem768x25519-sha256` to force the lane if the
default client order would pick something else.

**7e. Board-to-board compatibility** (a second board's stock 9.6p1 client →
the target's `:2222` — must still work, negotiating `sntrup761` and keeping
`ssh-ed25519`):

```bash
ssh <board2> "ssh -v -p 2222 -o BatchMode=yes <user>@<jetson-ip> hostname"
```

**Gate 5:** pinned fingerprints (trusted read == wire read); workstation
BatchMode login under `StrictHostKeyChecking=yes` with zero warnings;
`mlkem768x25519-sha256` negotiated; board-to-board 9.6p1 client still
logs in (sntrup761 fallback).

## 8. Optional production migration

The companion script `ssh-pqc-cutover.sh` (v1.0) promotes the `/opt`
binary onto `:22` in two phases with `--rollback`. Acquire it and verify
the checksum BEFORE running it with root privileges:

```bash
curl -fsSLO https://www.jetson-ai-lab.com/code-samples/pqc-ssh/ssh-pqc-cutover.sh
echo "8a6c6e0da913453c931f073e8613cd152e57ce3b92a722e86111986a9324b474  ssh-pqc-cutover.sh" | sha256sum -c -
```

The checksum must match this exact tutorial version — re-check it if you
modify the script.

**Prerequisite — the script REFUSES Phase A without a KEX drop-in.** It
requires an existing `/etc/ssh/sshd_config.d/*.conf` that sets
`KexAlgorithms`; a stock install has none. Create one first. Complete
example, compatible with the STOCK 9.6p1 binary (no ML-KEM-only names —
the script introduces those in phase B):

```
# /etc/ssh/sshd_config.d/99-pqc-kex.conf — stock-binary-compatible
# pre-cutover hardening. The cutover script requires the KexAlgorithms
# line; the rest is recommended hardening (adjust to your policy).
KexAlgorithms sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org
HostKeyAlgorithms ssh-ed25519,rsa-sha2-512,rsa-sha2-256
PasswordAuthentication no
AuthenticationMethods publickey
```

Validation gate — the STOCK binary must accept it, and a fresh login must
still work after the restart:

```bash
sudo /usr/sbin/sshd -t
```

```bash
sudo systemctl restart ssh
```

Log in fresh from your workstation and confirm access. If the gate fails
or the fresh login breaks, delete the file
(`sudo rm /etc/ssh/sshd_config.d/99-pqc-kex.conf`) and restart ssh — that
fully restores the stock configuration:

**Preflight gate:**

```bash
ssh <node> "grep -l '^KexAlgorithms ' /etc/ssh/sshd_config.d/*.conf"
```

Must return exactly the intended drop-in file. Then read-only posture checks
before touching anything:

```bash
sudo bash ssh-pqc-cutover.sh --status
```

```bash
sudo bash ssh-pqc-cutover.sh --dry-run
```

Sequencing per node (one node at a time, leaf first; verify between phases;
`KillMode=process` keeps live sessions alive):

```bash
sudo bash ssh-pqc-cutover.sh --phase-a
```

**Banner expectation is the version you installed** (`OpenSSH_10.6` on the
Lane A pins). Verify from the workstation: banner matches the installed
version, `:22` host key UNCHANGED (a BatchMode login with zero known_hosts
warnings proves it), board-to-board BatchMode login works. Then:

```bash
sudo bash ssh-pqc-cutover.sh --phase-b
```

Verify the **negotiated** KEX: workstation gets
`mlkem768x25519-sha256`; board-to-board 9.6p1 clients get
`sntrup761x25519-sha512@openssh.com`.

**Lessons baked into the script (each was a live failure):**

- **Disable `ssh.socket` before the restart.** Ubuntu 24.04 socket activation
  binds `:22` in the socket unit and passes the listener fd to sshd; a sshd
  built without systemd support ignores the fd and binds itself, dying with
  `Address already in use` → restart loop → `:22` dark while already-open
  sessions survive (`KillMode=process`). Prior socket enablement state is
  recorded; rollback re-enables it at boot only (`enable` without `--now`
  avoids a runtime bind conflict).
- **`Type=simple` in the ExecStart override**, not `Type=notify` (the vendor
  unit is notify; non-systemd sshd never sends `READY=1`).
- **Assert a `:22` listener after every restart** (`ss -tln` via process
  substitution under pipefail — see the shellcheck skill's SC2337 rule).
  `systemctl is-active` passes on a service that died on bind moments later.
- **Never end a helper on a failing test under `set -e`.** `hostkey_lines`
  iterated `[ -f "$f" ] && echo ...`; a retired host key made the LAST
  iteration fail, so the function returned 1 and the script aborted silently
  right after the KEX backup — no ERROR line, no `PHASE_A_OK`. Use if/then
  and `return 0`.
- **Generate the HostKey drop-in from keys that EXIST.** A static three-line
  drop-in fails `sshd -t` on a node that retired a key type. For the loop
  that emits lines, obey the shellcheck skill's set -e loop rule.
- **Rollback order: KEX backup first, override second.** The stock
  `ExecStartPre=/usr/sbin/sshd -t` aborts on the mlkem KEX name, so the
  override must exist until the KEX line is stock again.
- **State the operation's DIRECTION before executing any state reversal.** An
  operator's "return"/"revert" can mean resume OR roll back — name the
  interpretation and resulting end-state in the same message, get agreement
  before the reversing path runs.

Lint before every push: `bash -n`, bare `shellcheck`, `shfmt -d -i 2 -ci`.

**Gate 6 (rollback readiness + fresh connections):** `--status` output shows
a backup for the KEX conf and the hostkey drop-in plan; banner matches the
installed version; `:22` host fingerprint unchanged; workstation +
board-to-board BatchMode logins pass; `ssh.socket` recorded state noted for
rollback.

## 9. Optional hybrid host signatures

The 10.6p2 build **generates the composite key automatically at install**
(§5) and the canary config (§6, no explicit `HostKey` lines) picks it up
automatically — `:2222` already offers `ssh-mldsa44-ed25519`. This section
is about **restricting** the offer and **pinning** the new fingerprint, not
building anything.

Version matrix (portable OpenSSH):

| Version | ML-DSA host keys |
|---|---|
| 10.4 / 10.5 | experimental, OFF by default, named `ssh-mldsa44-ed25519@openssh.com` |
| 10.6 | default-on, bare name `ssh-mldsa44-ed25519`; 10.6+ cannot LOAD old-suffix keys — regenerate, never reuse |
| 10.7 | also adds `ssh-mldsa87-p384`; hybrid keys become PREFERRED by default; 10.7p1 and 10.7p2 tarballs are identical |

Keygen type is the COMPOSITE name (smoke-test in `/tmp` if unsure):

```bash
ssh-keygen -t mldsa44-ed25519 -f /tmp/mldsa-test -N ''
```

(a bare `mldsa44` is rejected as "unknown key type"). Public key line ~1.9 KB.

**Per-config-shape enable recipe (both proven):**

- Config with an **explicit `HostKey` list**: append
  `HostKey /opt/openssh/etc/ssh_host_mldsa44_ed25519_key` — explicit lists
  load ONLY the named files, so the new key is invisible without this line.
- Config with **NO `HostKey` lines** (the §6 config above): automatic
  pickup; nothing to add for loading.
- Optional restriction (both shapes): append
  `HostKeyAlgorithms ssh-mldsa44-ed25519,ssh-ed25519` — first-obtained-value
  semantics apply, so this wins only when no HostKeyAlgorithms line already
  exists.

Gate the config and restart the canary:

```bash
sudo /opt/openssh/sbin/sshd -t -f /opt/openssh/etc/sshd_config.pqc
```

```bash
sudo systemctl restart openssh-pqc
```

**If §8 promoted `:22`, gate and restart that path too** (the `/opt`
binary serves both lanes; `:22` stays ed25519 — no ML-DSA key in
`/etc/ssh`):

```bash
sudo /opt/openssh/sbin/sshd -t -f /etc/ssh/sshd_config && sudo systemctl restart ssh
```

**Wire-verify-then-pin FIRST** (the ML-DSA fingerprint is NEW per node; the
strict negotiation test below fails under `StrictHostKeyChecking=yes` until
this key is pinned — and a pipe grep alone proves nothing about
authentication, so both a verified capture and a required rc=0 appear
here):

```bash
KEYDIR=$(mktemp -d) && chmod 700 "$KEYDIR"
"$PQC_BIN/ssh-keyscan" -T 6 -t ssh-mldsa44-ed25519 -p 2222 <jetson-ip> > "$KEYDIR/mldsa.keys" && "$PQC_BIN/ssh-keygen" -lf "$KEYDIR/mldsa.keys"
```

```bash
ssh <node> "sudo /opt/openssh/bin/ssh-keygen -lf /opt/openssh/etc/ssh_host_mldsa44_ed25519_key"
```

Fingerprints must match (wire capture vs trusted-channel node-side read),
then pin the verified capture — exactly this file, no second scan:

```bash
cp ~/.ssh/known_hosts ~/.ssh/known_hosts.bak-ml-dsa-$(date +%Y%m%d) && cat "$KEYDIR/mldsa.keys" >> ~/.ssh/known_hosts && rm -rf "$KEYDIR"
```

**Negotiation evidence + authenticated completion** (availability ≠
effective config ≠ negotiated — this proves the third, AND that the session
actually authenticated; the grep lines can appear even when authentication
fails, so rc=0 is required):

```bash
"$PQC_BIN/ssh" -v -p 2222 -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlgorithms=ssh-mldsa44-ed25519 <user>@<jetson-ip> hostname > /tmp/pqc-mldsa-probe.log 2>&1; rc=$?; grep -E 'Server host key|kex: algorithm' /tmp/pqc-mldsa-probe.log; grep -q 'Server host key: ssh-mldsa44-ed25519' /tmp/pqc-mldsa-probe.log && grep -q 'kex: algorithm: mlkem768x25519-sha256' /tmp/pqc-mldsa-probe.log && test "$rc" -eq 0 && echo "NEGOTIATION_EVIDENCE_OK"
```

The `-o HostKeyAlgorithms=ssh-mldsa44-ed25519` explicitly selects the
ML-DSA host key for this test — without it, a client whose default order
lists Ed25519 first would negotiate `ssh-ed25519` even though the server
offers ML-DSA, and the test would pass for the wrong reason.

Expect `Server host key: ssh-mldsa44-ed25519 SHA256:…`,
`kex: algorithm: mlkem768x25519-sha256`, and `NEGOTIATION_EVIDENCE_OK`
(the gate requires both observed algorithms AND authenticated completion —
`NEGOTIATION_EVIDENCE_OK` means ML-DSA host key + ML-KEM KEX seen in the
log, `rc=0`; a grep line alone can appear on a failed auth). A 9.6p1
board-to-board client must still show `ssh-ed25519` (it skips unknown
types).

Host-key TYPE is chosen by the CLIENT's preference among the server's
offered types. A 10.6+ client whose effective list starts with
`ssh-mldsa44-ed25519` negotiates it automatically once the server offers
it — no client config change. 9.6p1 clients skip unknown types and keep
`ssh-ed25519`, so board-to-board is unaffected.

**Gate 7:** workstation aliases negotiate `ssh-mldsa44-ed25519` with
matching fingerprint, zero warnings; board-to-board 9.6p1 clients still
`ssh-ed25519`; `:22` fingerprints unchanged; both config paths gated and
both services restarted (if §8 ran).

## 10. Rollback and reboot validation

**Canary (`:2222`) rollback.** Safe to remove anytime — EXCEPT when §8
promoted `:22`: the `/opt` binaries then serve production SSH, and deleting
them leaves the `:22` override pointing at a missing binary (ssh.service
fails on next restart). Ordering is mandatory:

If §8 was executed, roll production back FIRST:

```bash
sudo bash ssh-pqc-cutover.sh --rollback
```

Then verify FRESH stock SSH access before touching `/opt` — a NEW
connection, not the session that ran the rollback:

```bash
/usr/bin/ssh -S none -o BatchMode=yes -o StrictHostKeyChecking=yes <node> hostname
```

(`-S none` guarantees a fresh connection even when an SSH multiplexer is
configured — a multiplexed session would reuse an existing channel and prove
nothing about post-rollback reachability.)

Only after that verification passes:

```bash
sudo systemctl disable --now openssh-pqc
```

Remove the firewall rules individually, then re-save (there is no
`netfilter-persistent delete` operation):

```bash
sudo iptables -D INPUT -s 192.168.1.0/24 -p tcp --dport 2222 -j ACCEPT
```

```bash
sudo netfilter-persistent save
```

Only now delete the isolated stack:

```bash
sudo rm -rf /opt/openssh /opt/openssl-3.5
```

Verify: stock `sshd` owns `:22`, `/usr/sbin/sshd -V` unchanged, no `/opt`
stack, and the fresh-stock-SSH check still passes after the cleanup.

**`:22` promotion rollback:**

```bash
sudo bash ssh-pqc-cutover.sh --rollback
```

Order matters (KEX backup first, override second — the script enforces it).
The script also REFUSES rollback when the KEX backup is missing while the
live KEX is ML-KEM-first, and validates the restored configuration with the
stock binary (`/usr/sbin/sshd -t`) BEFORE removing the override — on
validation failure it restores the pre-rollback config on disk and leaves
the override in place, so `:22` keeps running and no invalid config can
strand a later restart or reboot.
`ssh.socket` re-enables at boot only. Verify: banner back to stock 9.6p1,
host fingerprint unchanged, `sshd -T` KEX stock, `sshd -t`-gated.

**Reboot validation checklist** (schedule one after any rollout):

```bash
sudo systemctl is-active openssh-pqc
```

```bash
sudo ss -tlnp | grep -E ':22 |:2222 '
```

```bash
"$PQC_BIN/ssh" -o BatchMode=yes -o StrictHostKeyChecking=yes <node> hostname
```

Fresh BatchMode login, zero warnings, mlkem negotiated; `ssh.socket`
posture matches the recorded state; host fingerprints unchanged. A reboot
is where a missing RuntimeDirectory, PidFile path, or socket-state bug
shows up — do not skip this check.

## 11. Troubleshooting

- **`openssh-server -V` is not an executable.** Use `/usr/sbin/sshd -V`
  (server) and `ssh -V` (client). Package names are not commands.
- **Tarball dir quirk (10.0p2 only):** `openssh-10.0p2.tar.gz` unpacks to
  `openssh-10.0p1/` (byte-identical to the p1 archive; `version.h` defines
  `SSH_PORTABLE "p2"`). 10.6p2 unpacks to `openssh-10.6p2/` — no quirk.
- **Doubled-path `ssh-keygen -A` failure:** `ssh-keygen -A -f /opt/openssh/etc`
  concatenates SSHDIR twice. `make install` already generates the host keys.
- **Silent `set -e` exit in `hostkey_lines()`:** a failed `[ -f ]` test on the
  LAST iteration returns 1 from the function; under `set -e` the script
  aborts silently right after the KEX backup. Use if/then and `return 0`.
- **`ssh.socket` bind conflict darkening `:22`:** the `/opt` sshd (no systemd
  support) ignores the inherited fd, binds itself → `Address already in use`
  → restart loop → `:22` dark. Disable `ssh.socket` first (record prior
  state); rollback re-enables at boot only.
- **`make install`'s `check-config` failure is ignored (make prefix `-`):**
  always run your own explicit `sshd -t` gates before restarting services.
- **First-obtained-value semantics:** sshd reads the FIRST obtained value per
  keyword (drop-ins lexically). A commented line means the default is live.
  Read the ACTUAL wired config before proposing any sshd edit — nodes do not
  share a layout (one lane wrote a dedicated `.pqc` file, another edited the
  stock-sample `/opt/openssh/etc/sshd_config` in place; its service runs
  `sshd -D` with no `-f`). Verify with `systemctl cat openssh-pqc.service`.
- **Cutover script refuses Phase A without a KEX drop-in** — a stock install
  can complete the canary and fail immediately at promotion. Create the
  hardening drop-in first; `grep -l '^KexAlgorithms '` is the preflight gate.
- **SC2337 / pipefail and bare-shfmt false diff:** assert listeners via
  process substitution under pipefail; lint with explicit `shfmt -d -i 2 -ci`.
- **`command -v a b c` lying:** it returns 0 if ANY is found — check each
  individually when the set matters.
- **`mvdan/shfmt` 404 vs `mvdan/sh`:** the module is `mvdan/sh`; the binary
  is `shfmt`.
- **Paste corruption:** multi-line pastes into a root shell mangle —
  standalone single-line root commands only.
- **Never block on background builds:** run long builds in the background,
  poll for output files, never wait for minutes.
- **Remote `nohup` needs `ssh -n` + `</dev/null`:** without both, the local
  call hangs until timeout even with stdout/stderr redirected. The remote
  process starts regardless — probe with `pgrep -f <marker>` on the next
  call instead of re-launching and double-building.
- **`KexAlgorithms` must name only algorithms the installed `/opt` binary
  knows:** same abort-on-unknown rule as port-22 drop-ins.
- **`INPUT DROP` firewall:** an unbound-port nc probe times out (`rc=124`)
  — that DROP policy, not service state, is why the canary port reads dead
  from the workstation. Add scoped `/24` ACCEPTs and persist.
- **`pkg-config` may be absent:** configure falls back to `-lfido2 -lcbor`, so
  `--with-security-key-builtin` works as long as `libfido2-dev` +
  `libfido2-1` are installed. Targeted dep install only — never blanket
  upgrade held packages.
- **Low-power boards: pin the build off busy cores.** If another service
  owns the high-capacity cores, compile with `taskset -c <free-cores>
  make -j4` and verify with `taskset -pc <make-pid>`.
- **Balance quotes in remote one-liners:** a single unbalanced quote inside
  an ssh command string makes the remote shell reject the WHOLE line; in a
  multi-host loop the symptom reads as a missing tail line.
- **`netfilter-persistent delete` does not exist** — remove rules
  individually with `iptables -D INPUT ...`, then re-save.

## 12. Tested versions and deployment evidence

**Measured in the validated deployment** (2026-12-31) on two NVIDIA Jetson
Orin-class boards and one additional ARM64 single-board computer, all
running Ubuntu 24.04, from a workstation client and board-to-board, with
`StrictHostKeyChecking=yes` and zero known_hosts warnings:

| Layer | Verified value |
|---|---|
| OpenSSL | 3.5.0 — sha256 `344d0a79f1a9b08029b0744e2cc401a43f9c90acd1044d09a530b4885a8e9fc0` |
| OpenSSH | 10.6p2 — sha256 `9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b` |
| Library resolution | `libssl.so.3`/`libcrypto.so.3` resolve ONLY to `/opt/openssl-3.5/lib` (both `openssl` and `sshd` binaries) |
| Negotiated KEX (workstation) | `mlkem768x25519-sha256` |
| Negotiated KEX (9.6p1 board client) | `sntrup761x25519-sha512@openssh.com` (fallback) |
| `:2222` host key | `ssh-mldsa44-ed25519` composite (fingerprint per node, pinned after trusted-channel == wire verification) |
| `:22` host key | classical `ssh-ed25519`, **unchanged** across the promotion (identity continuity) |
| Auth policy (both lanes) | `passwordauthentication no` / `authenticationmethods publickey` (`sshd -T` readback) |
| Board-to-board | 9.6p1 clients negotiate sntrup761 + ed25519 on both `:22` and `:2222` |

Reboot persistence is NOT a measured result of that deployment — it is a
required validation step for your rollout (run the §10 checklist after a
reboot and record the result in your receipt).

**Receipt template** (fill per node):

```
Node / lane (A or B) / date / operator:
Versions: OpenSSL <ver> sha256 <hash> | OpenSSH <ver> sha256 <hash>
Gates: baseline PASS (9.6p1, 3.0.13, no /opt, :22 listening) — all PASS
Library resolution: ldd shows libssl/libcrypto ONLY /opt/openssl-3.5/lib
KEX negotiated: mlkem768x25519-sha256 (wire proof line)
Host keys: :22 ed25519 <fp> unchanged | :2222 ed25519 <fp> | :2222 mldsa <fp>
Auth policy: passwordauthentication no / authenticationmethods publickey (sshd -T readback)
Firewall: rules added <list>, netfilter-persistent saved
Client proof: BatchMode login StrictHostKeyChecking=yes zero warnings
Board-to-board proof: 9.6p1 client negotiates sntrup761 + ed25519
Deviation list:
```

**Acceptance criteria for your rollout** (validate these, don't assume them
from the table above): every gate passed with its label; zero known_hosts
warnings on any login; fingerprints verified trusted-channel == wire before
pinning; board-to-board paths all PASS; **reboot persistence verified**
(services active, listener asserted, fingerprints unchanged after reboot,
per the §10 checklist); receipt saved with the rollout.

**Companion script lint** before any handoff:

```bash
bash -n ssh-pqc-cutover.sh
```

```bash
shellcheck ssh-pqc-cutover.sh
```

```bash
shfmt -d -i 2 -ci ssh-pqc-cutover.sh
```

**`/tmp` is boot-ephemeral** on most distros (`tmpfiles.d` clears /tmp at
boot): `/opt` installs and services persist, scripts do not. Restage the
build scripts or re-run the download step for rebuilds.