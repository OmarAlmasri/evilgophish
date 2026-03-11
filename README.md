# EvilGoPhish — Fixed Scripts

> Fixed `setup.sh`, `start.sh`, and `stop.sh` scripts for [fin3ss3g0d/evilgophish](https://github.com/fin3ss3g0d/evilgophish) — drop-in replacements that fix critical installation bugs present in the original repository.

---

## ⚠️ Legal Disclaimer

These scripts are intended **strictly for authorized security assessments, red team exercises, and educational purposes only.**

- You **must** have written authorization from the target organization before use
- AWS deployments require submitting a [Simulated Events Form](https://aws.amazon.com/security/penetration-testing/) at least 2 weeks before go-live
- Unauthorized use against systems you do not own or have explicit permission to test is **illegal** and **unethical**
- The author assumes no liability for misuse of this tool

**By using these scripts you confirm you have the necessary legal authorization to conduct your assessment.**

---

## Background

The original EvilGoPhish `setup.sh` has several critical bugs that prevent successful installation on modern systems. This repository provides three fixed drop-in replacement scripts that resolve all known issues.

No modifications to the EvilGoPhish source code are required — just replace the scripts.

---

## What Was Fixed

### `setup.sh`

| Bug | Original Behavior | Fix |
|-----|-------------------|-----|
| Dynamic Go version fetch | `curl` fetched latest Go (1.26+) which has breaking runtime changes incompatible with EvilGoPhish dependencies | Go installed via `apt` — stable and always compatible |
| `resolv.conf` destruction | Script symlinked `/etc/resolv.conf` to `/run/systemd/resolve/resolv.conf` then stopped `systemd-resolved` — resulting in a broken symlink and permanent DNS failure | DNS written directly to `/etc/resolv.conf` (`8.8.8.8` / `1.1.1.1`) without touching symlinks or services |
| Silent build failures | Script reported `[+] success` even when Go binaries failed to compile | Post-build verification added — script exits with a clear error if any binary is missing |

### `start.sh` *(new — not in original)*

- Starts EvilFeed and GoPhish as background processes (`nohup`)
- Launches Evilginx3 interactively in the foreground (required — it is a CLI application and cannot run headlessly)
- Auto-extracts and displays the GoPhish admin password from logs on startup
- Saves all PIDs to `.evilgophish.pids` for clean shutdown
- Tails all logs in real time after startup
- Supports `-developer` flag for local testing (self-signed certs, no Let's Encrypt)

### `stop.sh` *(new — not in original)*

- Kills all three services cleanly using the saved PID file
- Falls back to `pkill` by process name if PID file is missing
- Preserves all logs on shutdown

---

## Requirements

| Requirement | Notes |
|-------------|-------|
| OS | Kali Linux or Ubuntu 22.04 LTS |
| Privileges | Root required |
| EvilGoPhish | Clone the original repo first — these scripts replace the originals |

---

## Installation

**Step 1 — Clone the original EvilGoPhish repository:**
```bash
git clone https://github.com/fin3ss3g0d/evilgophish
cd evilgophish
```

**Step 2 — Download and replace the scripts:**
```bash
# Download fixed scripts into the evilgophish directory
wget https://raw.githubusercontent.com/OmarAlmasri/evilgophish-fixed/main/setup_new.sh
wget https://raw.githubusercontent.com/OmarAlmasri/evilgophish-fixed/main/start.sh
wget https://raw.githubusercontent.com/OmarAlmasri/evilgophish-fixed/main/stop.sh
chmod +x setup.sh start.sh stop.sh
```

**Step 3 — Pre-install Go via apt:**
```bash
sudo apt install golang-go -y
go version
```

**Step 4 — Run setup:**
```bash
sudo bash setup.sh <root_domain> "<subdomain(s)>" <root_domain_bool> <feed_bool> <rid_replacement>
```

**Example:**
```bash
sudo bash setup.sh example.com "login account" false true user_id
```

| Parameter | Description | Example |
|-----------|-------------|---------|
| `root_domain` | Your phishing domain | `example.com` |
| `subdomain(s)` | Space-separated list of subdomains to proxy to Evilginx3 | `"login account"` |
| `root_domain_bool` | Proxy root domain to Evilginx3 (`true`/`false`) | `false` |
| `feed_bool` | Enable EvilFeed live feed (`true`/`false`) | `true` |
| `rid_replacement` | Replaces GoPhish default `rid` tracking param in URLs | `user_id` |

**Step 5 — Verify all three binaries compiled:**
```bash
ls -lh gophish/gophish
ls -lh evilfeed/evilfeed
ls -lh evilginx3/evilginx3
```

All three must exist before running `start.sh`.

---

## Usage

### Start

**Local / developer mode (recommended for testing — self-signed certs):**
```bash
sudo bash start.sh -developer
```

**Production mode (requires real domain + Let's Encrypt):**
```bash
sudo bash start.sh
```

On startup you will see:
- EvilFeed and GoPhish confirmed running with their PIDs
- GoPhish admin password extracted and displayed
- Evilginx3 CLI launches interactively in the same terminal

> **Note:** Open a second terminal tab to monitor logs or run `stop.sh` while Evilginx3 is running.

### Stop

```bash
sudo bash stop.sh
```

### Monitor Logs

```bash
tail -f logs/evilfeed.log
tail -f logs/gophish.log
# Evilginx3 output appears directly in your terminal
```

---

## Dashboards

| Service | URL | Notes |
|---------|-----|-------|
| GoPhish Admin | `https://127.0.0.1:3333` | Accept self-signed cert warning |
| EvilFeed UI | `http://127.0.0.1:1337` | Live session feed |

**GoPhish default credentials:**
```
Username: admin
Password: auto-generated — displayed by start.sh on first run
          or run: grep "Please login" logs/gophish.log
```
Change the password immediately after first login.

---

## Local Testing (No Domain Required)

Add all required subdomains to `/etc/hosts` on your test machine:
```
127.0.0.1   yourdomain.com
127.0.0.1   login.yourdomain.com
127.0.0.1   account.yourdomain.com
127.0.0.1   m365.yourdomain.com
```

Configure Evilginx3:
```
config domain yourdomain.com
config ipv4 127.0.0.1
phishlets hostname <phishlet> yourdomain.com
phishlets enable <phishlet>
lures create <phishlet>
lures get-url 0
```

---

## MITRE ATT&CK Mapping

| Technique | ID |
|-----------|----|
| Phishing | T1566 |
| Steal Web Session Cookie | T1539 |
| Use Alternate Authentication Material: Web Session Cookie | T1550.004 |
| Adversary-in-the-Middle | T1557 |

---

## Credits

- Original EvilGoPhish: [fin3ss3g0d](https://github.com/fin3ss3g0d/evilgophish)
- Evilginx3: [kgretzky](https://github.com/kgretzky/evilginx2)
- GoPhish: [gophish](https://github.com/gophish/gophish)