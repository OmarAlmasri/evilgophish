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
function print_warning () {
    echo -e "[${script_name}] \x1B[01;33m[!]\x1B[0m $1"
}

# ============================================================
# USAGE:
#   sudo bash start.sh              -> production mode
#   sudo bash start.sh -developer   -> local/dev mode (self-signed certs)
#
# HOW IT WORKS:
#   - EvilFeed  → background (nohup) → logs/evilfeed.log
#   - GoPhish   → background (nohup) → logs/gophish.log
#   - Evilginx3 → foreground interactive CLI (must be interactive)
#
# NOTE: Evilginx3 cannot run headlessly - it is an interactive CLI.
#       Run this script in a dedicated terminal window/tab.
#       Open a second terminal tab to monitor logs or run stop.sh.
#
# STOP background services:
#   sudo bash stop.sh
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

# Base directory
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${BASE_DIR}/logs"
PID_FILE="${BASE_DIR}/.evilgophish.pids"

mkdir -p "${LOG_DIR}"

# ============================================================
# Check all binaries exist
# ============================================================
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

# ============================================================
# Kill any leftover processes from previous runs
# ============================================================
if [[ -f "${PID_FILE}" ]]; then
    print_info "Found existing PID file - stopping previous instance..."
    while IFS= read -r pid; do
        if kill -0 "${pid}" 2>/dev/null; then
            kill "${pid}" 2>/dev/null
            print_good "Killed PID ${pid}"
        fi
    done < "${PID_FILE}"
    rm -f "${PID_FILE}"
    sleep 1
fi
pkill -f "./evilfeed"  2>/dev/null || true
pkill -f "./gophish"   2>/dev/null || true
pkill -f "./evilginx3" 2>/dev/null || true
sleep 1

# ============================================================
# Start EvilFeed in background
# ============================================================
print_info "Starting EvilFeed in background..."
cd "${BASE_DIR}/evilfeed" || exit 1
nohup ./evilfeed > "${LOG_DIR}/evilfeed.log" 2>&1 &
EVILFEED_PID=$!
sleep 1

if kill -0 "${EVILFEED_PID}" 2>/dev/null; then
    print_good "EvilFeed running! PID: ${EVILFEED_PID} | Log: logs/evilfeed.log"
else
    print_error "EvilFeed failed to start! Check logs/evilfeed.log"
    cat "${LOG_DIR}/evilfeed.log"
    exit 1
fi

# ============================================================
# Start GoPhish in background
# ============================================================
print_info "Starting GoPhish in background..."
cd "${BASE_DIR}/gophish" || exit 1
nohup ./gophish > "${LOG_DIR}/gophish.log" 2>&1 &
GOPHISH_PID=$!
sleep 2

if kill -0 "${GOPHISH_PID}" 2>/dev/null; then
    print_good "GoPhish running! PID: ${GOPHISH_PID} | Log: logs/gophish.log"
    # Extract auto-generated admin password
    GOPHISH_PASS=$(grep -oP '(?<=Please login with the username admin and password )[^ "]+' "${LOG_DIR}/gophish.log" 2>/dev/null || true)
    if [[ -n "${GOPHISH_PASS}" ]]; then
        echo ""
        echo -e "  \x1B[01;33m[!] GoPhish Admin Password: ${GOPHISH_PASS}\x1B[0m"
        echo -e "  \x1B[01;33m[!] Save this before continuing!\x1B[0m"
        echo ""
    else
        print_warning "Could not extract GoPhish password automatically"
        print_warning "Run: grep 'Please login' logs/gophish.log"
    fi
else
    print_error "GoPhish failed to start! Check logs/gophish.log"
    cat "${LOG_DIR}/gophish.log"
    exit 1
fi

# ============================================================
# Save PIDs for stop.sh
# ============================================================
echo "${EVILFEED_PID}"  > "${PID_FILE}"
echo "${GOPHISH_PID}"  >> "${PID_FILE}"

cd "${BASE_DIR}"

# ============================================================
# Status dashboard
# ============================================================
echo ""
echo "  ┌─────────────────────────────────────────────────────┐"
echo "  │         EVILGOPHISH - BACKGROUND SERVICES           │"
echo "  ├─────────────────────────────────────────────────────┤"
printf "  │  %-20s PID: %-6s  [RUNNING]        │\n" "EvilFeed"  "${EVILFEED_PID}"
printf "  │  %-20s PID: %-6s  [RUNNING]        │\n" "GoPhish"   "${GOPHISH_PID}"
echo "  │  Evilginx3           [STARTING BELOW...]            │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  GoPhish Dashboard → https://127.0.0.1:3333         │"
echo "  │  EvilFeed UI       → http://127.0.0.1:1337          │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  MONITOR LOGS (open a second terminal tab)          │"
echo "  │  tail -f logs/evilfeed.log                          │"
echo "  │  tail -f logs/gophish.log                           │"
echo "  ├─────────────────────────────────────────────────────┤"
echo "  │  Stop background services → sudo bash stop.sh       │"
echo "  └─────────────────────────────────────────────────────┘"
echo ""
print_info "Launching Evilginx3 interactively in this terminal..."
print_info "Open a second terminal tab to monitor logs or run stop.sh"
echo ""
sleep 2

# ============================================================
# Launch Evilginx3 interactively in the foreground
# This MUST be interactive - it cannot run headlessly
# This terminal is now dedicated to the Evilginx3 CLI
# ============================================================
cd "${BASE_DIR}/evilginx3" || exit 1
sudo ./evilginx3 -p ./phishlets -t ./redirectors ${DEVELOPER_FLAG}

# If evilginx3 exits, clean up background services too
echo ""
print_warning "Evilginx3 has exited. Stopping background services..."
cd "${BASE_DIR}"
sudo bash stop.sh
