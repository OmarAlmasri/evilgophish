#!/usr/bin/env bash

script_name="evilgophish stop"

function print_good () {
    echo -e "[${script_name}] \x1B[01;32m[+]\x1B[0m $1"
}
function print_error () {
    echo -e "[${script_name}] \x1B[01;31m[-]\x1B[0m $1"
}
function print_info () {
    echo -e "[${script_name}] \x1B[01;34m[*]\x1B[0m $1"
}

if [[ "$(whoami)" != root ]]; then
    print_error "You need root privileges to run this script."
    exit 1
fi

print_info "Stopping EvilGoPhish stack..."

# Kill tmux session
if tmux has-session -t evilgophish 2>/dev/null; then
    tmux kill-session -t evilgophish
    print_good "tmux session killed!"
else
    print_info "No tmux session found - checking for loose processes..."
fi

# Kill any remaining processes
pkill -f "evilfeed"  2>/dev/null && print_good "evilfeed stopped!"  || true
pkill -f "gophish"   2>/dev/null && print_good "gophish stopped!"   || true
pkill -f "evilginx3" 2>/dev/null && print_good "evilginx3 stopped!" || true

print_good "EvilGoPhish stack stopped cleanly."
