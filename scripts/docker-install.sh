#!/usr/bin/env bash
#
# docker-install.sh - ensure Docker is installed, running and usable.
#
# Idempotent: exits 0 when Docker is already installed and the current user can
# talk to the daemon. If Docker is missing on Linux it installs it, starts the
# daemon, and adds the current user to the docker group. Uses sudo (or runs
# directly when root) only when a change is needed.
#
set -Eeuo pipefail

say()  { printf '%s\n' "$*"; }
warn() { printf 'warn: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

docker_works() { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }

as_root() {
    if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
        "$@"
    else
        command -v sudo >/dev/null 2>&1 || die "not root and sudo is not installed; cannot run: $*"
        sudo "$@"
    fi
}

install_docker() {
    say "Docker is not installed; installing it..."
    if command -v apt-get >/dev/null 2>&1; then
        as_root env DEBIAN_FRONTEND=noninteractive apt-get update -qq
        as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io
    elif command -v dnf >/dev/null 2>&1; then
        as_root dnf install -y docker
    elif command -v yum >/dev/null 2>&1; then
        as_root yum install -y docker
    elif command -v apk >/dev/null 2>&1; then
        as_root apk add --no-cache docker
    elif command -v pacman >/dev/null 2>&1; then
        as_root pacman -Sy --noconfirm docker
    else
        die "Docker is not installed and no supported package manager was found"
    fi
    command -v docker >/dev/null 2>&1 || die "Docker package installed but the docker command is still missing"
}

start_daemon() {
    if command -v systemctl >/dev/null 2>&1; then
        as_root systemctl enable --now docker >/dev/null 2>&1 \
            || as_root systemctl start docker >/dev/null 2>&1 || true
    elif command -v service >/dev/null 2>&1; then
        as_root service docker start >/dev/null 2>&1 || true
    elif command -v rc-service >/dev/null 2>&1; then
        as_root rc-service docker start >/dev/null 2>&1 || true
    fi
}

add_user_to_group() {
    local user
    user="$(id -un)"
    if [[ "$(id -u)" -eq 0 ]]; then return 0; fi
    if ! getent group docker >/dev/null 2>&1; then
        as_root groupadd docker >/dev/null 2>&1 || true
    fi
    if id -nG "$user" 2>/dev/null | tr ' ' '\n' | grep -qx docker; then return 0; fi
    as_root usermod -aG docker "$user" || die "failed to add '$user' to the docker group"
    say "Added '$user' to the 'docker' group (a new login or 'newgrp docker' is needed in existing shells)."
    # Best effort: let this CI session reach the socket before it re-logs in.
    if [[ -S /var/run/docker.sock ]] && command -v setfacl >/dev/null 2>&1; then
        as_root setfacl -m "u:$user:rw" /var/run/docker.sock >/dev/null 2>&1 || true
    fi
}

main() {
    local os i
    os="$(uname -s)"

    if docker_works; then
        say "Docker is installed and usable."
        exit 0
    fi

    case "$os" in
        Linux) ;;
        Darwin) die "Docker is not usable. Start Docker Desktop or install it from https://docs.docker.com/desktop/setup/install/mac-install/." ;;
        MINGW*|MSYS*|CYGWIN*) die "Docker is not usable. Start Docker Desktop or install it from https://docs.docker.com/desktop/setup/install/windows-install/." ;;
        *) die "Docker is not usable on $os; install it manually." ;;
    esac

    if ! command -v docker >/dev/null 2>&1; then install_docker; fi
    start_daemon
    add_user_to_group

    for ((i = 0; i < 30; i++)); do
        if docker_works; then
            say "Docker is installed and usable."
            exit 0
        fi
        sleep 1
    done

    if command -v sg >/dev/null 2>&1 && sg docker -c 'docker info' >/dev/null 2>&1 </dev/null; then
        say "Docker is installed and usable through the docker group. Run 'newgrp docker' or open a new shell."
        exit 0
    fi

    die "Docker is installed but not usable (daemon not running or user cannot access the socket)."
}

main "$@"
