#!/usr/bin/env bash

script_name="evilgophish start"

function print_good () {
    echo -e "[${script_name}] \x1B[01;32m[+]\x1B[0m $1"
}
function print_error () {
    echo -e "[${script_name}] \x1B[01;31m[-]\x1B[0m $1"
}
function print_info () {
    echo -e "[${script_name}] \x1B[01;34m[*]\x1B[0m $1"
}

# ============================================================
# USAGE:
#   sudo bash start.sh              -> production mode
#   sudo bash start.sh -developer   -> local/dev mode (self-signed certs, no Let's Encrypt)
# ============================================================

DEVELOPER_FLAG=""
if [[ "${1}" == "-developer" ]]; then
    DEVELOPER_FLAG="-developer"
    print_info "Developer mode enabled - using self-signed certificates"
fi

# Check root
if [[ "$(whoami)" != root ]]; then
    print_error "You need root privileges to run this script."
    exit 1
fi

# Base directory - always run from evilgophish root
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Check all binaries exist before starting
print_info "Checking binaries..."
all_good=true
[[ -f "${BASE_DIR}/gophish/gophish" ]]      || { print_error "gophish binary missing   - run setup.sh first"; all_good=false; }
[[ -f "${BASE_DIR}/evilfeed/evilfeed" ]]    || { print_error "evilfeed binary missing  - run setup.sh first"; all_good=false; }
[[ -f "${BASE_DIR}/evilginx3/evilginx3" ]]  || { print_error "evilginx3 binary missing - run setup.sh first"; all_good=false; }
if [[ "${all_good}" == false ]]; then
    print_error "Missing binaries. Run: sudo bash setup.sh <args> first."
    exit 1
fi
print_good "All binaries found!"

# Check tmux is installed
if ! command -v tmux &>/dev/null; then
    print_error "tmux is not installed. Run: sudo apt install tmux -y"
    exit 1
fi

# Kill any existing evilgophish tmux session cleanly
if tmux has-session -t evilgophish 2>/dev/null; then
    print_info "Existing evilgophish tmux session found - killing it..."
    tmux kill-session -t evilgophish
    sleep 1
    print_good "Existing session killed!"
fi

# Kill any leftover processes from previous runs
print_info "Cleaning up any leftover processes..."
pkill -f "evilfeed"  2>/dev/null || true
pkill -f "gophish"   2>/dev/null || true
pkill -f "evilginx3" 2>/dev/null || true
sleep 1

print_info "Starting EvilGoPhish stack..."

# ============================================================
# Create tmux session with 3 named windows
# Layout:
#   Window 0: evilfeed  (live feed server)
#   Window 1: gophish   (campaign GUI + phish server)
#   Window 2: evilginx3 (AiTM reverse proxy)
# ============================================================

# Window 0 - EvilFeed
tmux new-session -d -s evilgophish -n "evilfeed" \
    "cd ${BASE_DIR}/evilfeed && sudo ./evilfeed; read -p 'EvilFeed exited. Press enter to close...'"

sleep 1

# Window 1 - GoPhish
tmux new-window -t evilgophish -n "gophish" \
    "cd ${BASE_DIR}/gophish && sudo ./gophish; read -p 'GoPhish exited. Press enter to close...'"

sleep 1

# Window 2 - Evilginx3
tmux new-window -t evilgophish -n "evilginx3" \
    "cd ${BASE_DIR}/evilginx3 && sudo ./evilginx3 -p ./phishlets -t ./redirectors ${DEVELOPER_FLAG} -g /home/omar/Tools/evilgophish-main/gophish/gophish.db; read -p 'Evilginx3 exited. Press enter to close...'"

# Set focus to evilginx3 window on attach (most interactive)
tmux select-window -t evilgophish:evilginx3

# ============================================================
print_good "EvilGoPhish stack started in tmux session: evilgophish"
echo ""
echo "  ┌─────────────────────────────────────────────────────┐"
echo "  │              EVILGOPHISH RUNNING                    │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  GoPhish Dashboard → https://127.0.0.1:3333         │"
echo "  │  EvilFeed UI       → http://127.0.0.1:1337          │"
echo "  │  Evilginx3 CLI     → interactive (tmux window)      │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  GoPhish default creds → admin / [check gophish     │"
echo "  │  window output for auto-generated password]         │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │           TMUX NAVIGATION                           │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  Attach to session  → tmux attach -t evilgophish    │"
echo "  │  Switch windows     → Ctrl+B then 0 / 1 / 2         │"
echo "  │  Window 0           → evilfeed                      │"
echo "  │  Window 1           → gophish                       │"
echo "  │  Window 2           → evilginx3  (default focus)    │"
echo "  │  Detach session     → Ctrl+B then D                 │"
echo "  │  Kill stack         → sudo bash stop.sh             │"
echo "  └─────────────────────────────────────────────────────┘"
echo ""
print_info "Attaching to session now... (Ctrl+B then D to detach)"
sleep 2

# Attach to the session
tmux attach -t evilgophish
