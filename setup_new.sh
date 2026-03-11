#!/usr/bin/env bash
# make our output look nice...
script_name="evilgophish setup"
function check_privs () {
    if [[ "$(whoami)" != root ]]; then
        print_error "You need root privileges to run this script."
        exit 1
    fi
}
function print_good () {
    echo -e "[${script_name}] \x1B[01;32m[+]\x1B[0m $1"
}
function print_error () {
    echo -e "[${script_name}] \x1B[01;31m[-]\x1B[0m $1"
}
function print_warning () {
    echo -e "[${script_name}] \x1B[01;33m[-]\x1B[0m $1"
}
function print_info () {
    echo -e "[${script_name}] \x1B[01;34m[*]\x1B[0m $1"
}
if [[ $# -ne 5 ]]; then
    print_error "Missing Parameters:"
    print_error "Usage:"
    print_error './setup <root domain> <subdomain(s)> <root domain bool> <feed bool> <rid replacement>'
    print_error " - root domain                     - the root domain to be used for the campaign"
    print_error " - subdomains                      - a space separated list of subdomains to proxy to evilginx3, can be one if only one"
    print_error " - root domain bool                - true or false to proxy root domain to evilginx3"
    print_error " - feed bool                       - true or false if you plan to use the live feed"
    print_error " - rid replacement                 - replace the gophish default \"rid\" in phishing URLs with this value"
    print_error "Example:"
    print_error '  ./setup.sh example.com "accounts myaccount" false true user_id'
    exit 2
fi
# Set variables from parameters
root_domain="${1}"
evilginx3_subs="${2}"
e_root_bool="${3}"
feed_bool="${4}"
rid_replacement="${5}"
evilginx_dir=$HOME/.evilginx
# Install needed dependencies
function install_depends () {
    print_info "Installing dependencies with apt"
    apt-get update
    apt-get install build-essential letsencrypt certbot wget git net-tools tmux openssl jq -y
    print_good "Installed dependencies with apt!"

    # FIX: Install Go via apt instead of downloading from source
    # Downloading from go.dev is unreliable - old versions are removed from CDN,
    # new versions break EvilGoPhish's dependencies. apt gives a stable compatible version.
    print_info "Installing Go via apt..."
    apt-get install golang-go -y
    # Ensure go binary is in PATH for root
    export PATH=$PATH:/usr/local/go/bin:/usr/lib/go/bin
    if ! command -v go &>/dev/null; then
        # Try common Go binary locations
        for gopath in /usr/lib/go/bin/go /usr/local/go/bin/go /usr/bin/go; do
            if [[ -f "${gopath}" ]]; then
                ln -sf "${gopath}" /usr/bin/go
                break
            fi
        done
    fi
    # Final check
    if ! command -v go &>/dev/null; then
        print_error "Go installation failed - cannot find go binary. Aborting!"
        exit 1
    fi
    print_good "Go installed: $(go version)"
}
# Configure and install evilginx3
function setup_evilginx3 () {
    # Prepare DNS for evilginx3
    evilginx3_cstring=""
    for esub in ${evilginx3_subs} ; do
        evilginx3_cstring+=${esub}.${root_domain}
        evilginx3_cstring+=" "
    done
    # Update /etc/hosts for local subdomains
    cp /etc/hosts /etc/hosts.bak
    sed -i "s|127.0.0.1.*|127.0.0.1 localhost ${evilginx3_cstring}${root_domain}|g" /etc/hosts

    # FIX: Do NOT delete or symlink resolv.conf
    # Original script symlinked to /run/systemd/resolve/resolv.conf then killed
    # systemd-resolved - resulting in a broken symlink and no DNS.
    # We write working DNS directly instead.
    print_info "Configuring DNS resolver..."
    chattr -i /etc/resolv.conf 2>/dev/null || true
    if [[ -L /etc/resolv.conf ]]; then
        rm -f /etc/resolv.conf
    fi
    echo "nameserver 8.8.8.8" > /etc/resolv.conf
    echo "nameserver 1.1.1.1" >> /etc/resolv.conf
    echo "options edns0" >> /etc/resolv.conf
    print_good "DNS resolver configured (8.8.8.8 / 1.1.1.1)"

    # Build evilginx3
    print_info "Building evilginx3..."
    cd evilginx3 || exit 1
    go build -o evilginx3
    if [[ ! -f evilginx3 ]]; then
        print_error "evilginx3 build failed!"
        exit 1
    fi
    cd ..
    print_good "Configured evilginx3!"
}
# Configure and install gophish
function setup_gophish () {
    print_info "Configuring gophish"
    # Setup live feed if selected
    if [[ $(echo "${feed_bool}" | grep -ci "true") -gt 0 ]]; then
        sed -i "s|\"feed_enabled\": false,|\"feed_enabled\": true,|g" gophish/config.json
        print_info "Building evilfeed..."
        cd evilfeed || exit 1
        go build
        if [[ ! -f evilfeed ]]; then
            print_error "evilfeed build failed!"
            exit 1
        fi
        cd ..
        print_good "Live feed configured! cd into evilfeed then launch binary with ./evilfeed to start!"
    fi
    # Replace rid with user input
    find . -type f -exec sed -i "s|user_id|${rid_replacement}|g" {} \;
    print_info "Building gophish..."
    cd gophish || exit 1
    go build
    if [[ ! -f gophish ]]; then
        print_error "gophish build failed!"
        exit 1
    fi
    cd ..
    print_good "Configured gophish!"
}
function main () {
    check_privs
    install_depends
    setup_gophish
    setup_evilginx3
    # Final verification - all three binaries must exist
    print_info "Verifying builds..."
    all_good=true
    [[ -f gophish/gophish ]]      && print_good "gophish binary:   OK" || { print_error "gophish binary:   MISSING"; all_good=false; }
    [[ -f evilfeed/evilfeed ]]    && print_good "evilfeed binary:  OK" || { print_error "evilfeed binary:  MISSING"; all_good=false; }
    [[ -f evilginx3/evilginx3 ]]  && print_good "evilginx3 binary: OK" || { print_error "evilginx3 binary: MISSING"; all_good=false; }
    if [[ "${all_good}" == true ]]; then
        print_good "Installation complete! All binaries built successfully."
        print_info "Start the stack with: sudo bash start.sh"
    else
        print_error "Installation completed with errors. Check missing binaries above."
    fi
    print_info "It is recommended to run all servers inside a tmux session to avoid losing them over SSH!"
}
main
