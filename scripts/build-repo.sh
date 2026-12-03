#!/usr/bin/env bash
set -Eeuo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
release_version=""
while (($#)); do
    case "$1" in
        --release)
            (($# >= 2)) || { echo "--release requires a version" >&2; exit 2; }
            release_version="$2"
            shift 2
            ;;
        --git-only)
            release_version=""
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--git-only | --release VERSION]"
            exit 0
            ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

build_arch="$(uname -m)"
[[ "$build_arch" == x86_64 || "$build_arch" == aarch64 ]] || {
    echo "Supported build architectures are x86_64 and aarch64; found $build_arch." >&2
    exit 1
}
if [[ -n "$release_version" && ! "$release_version" =~ ^[0-9]+([.][A-Za-z0-9]+)*$ ]]; then
    echo "Release version must be Arch-compatible, for example 1.2.3." >&2
    exit 2
fi

builder="$(id -un)"
if [[ "$(id -u)" -eq 0 ]]; then
    builder=builder
    id "$builder" >/dev/null 2>&1 || useradd --create-home --shell /bin/bash "$builder"
fi
command -v makepkg >/dev/null 2>&1 || { echo "Run this in an Arch Linux build environment with base-devel." >&2; exit 1; }
if [[ -n "${REPO_SIGNING_PRIVATE_KEY:-}" ]]; then
    echo "Do not pass private keys to build-repo.sh via REPO_SIGNING_PRIVATE_KEY; import it into GPG first." >&2
    exit 2
fi
if [[ -n "${REPO_SIGNING_KEY_ID:-}" && ! "${REPO_SIGNING_KEY_ID}" =~ ^[[:xdigit:]]{16,64}$ ]]; then
    echo "REPO_SIGNING_KEY_ID must be the full hexadecimal GPG fingerprint (16 to 64 characters)." >&2
    exit 2
fi
if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]]; then
    if [[ "$(id -u)" -eq 0 ]]; then
        runuser -u "$builder" -- gpg --batch --list-secret-keys "$REPO_SIGNING_KEY_ID" >/dev/null 2>&1 || {
            echo "Signing key $REPO_SIGNING_KEY_ID is not imported for $builder." >&2
            exit 1
        }
    else
        gpg --batch --list-secret-keys "$REPO_SIGNING_KEY_ID" >/dev/null 2>&1 || {
            echo "Signing key $REPO_SIGNING_KEY_ID is not available in this user's GPG keyring." >&2
            exit 1
        }
    fi
fi

output_dir="$repo_root/output/packages"
tmp_root="$(mktemp -d "${TMPDIR:-/tmp}/synapse-pkgbuild.XXXXXXXX")"
trap 'rm -rf -- "$tmp_root"' EXIT
if [[ "$(id -u)" -eq 0 ]]; then
    chown "$builder:$builder" "$tmp_root"
    chmod 0755 "$tmp_root"
fi
install -d -m 0755 "$output_dir"
if [[ "$(id -u)" -eq 0 ]]; then
    chown -R "$builder:$builder" "$output_dir"
fi

git_count="$(git -c safe.directory="$repo_root" -C "$repo_root" rev-list --count HEAD 2>/dev/null || echo "${GITHUB_RUN_NUMBER:-1}")"
git_hash="$(git -c safe.directory="$repo_root" -C "$repo_root" rev-parse --short=8 HEAD 2>/dev/null || printf '%s' "${GITHUB_SHA:-local000}" | cut -c1-8)"
git_version="0.1.0.r${git_count}.g${git_hash}"
mapfile -t tool_names < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$repo_root/packaging/tools.list")
((${#tool_names[@]})) || { echo "No tools listed in packaging/tools.list" >&2; exit 1; }

build_one() {
    local tool="$1" channel="$2" pkgname pkgver build_dir
    if [[ "$channel" == git ]]; then
        pkgname="${tool}-git"
        pkgver="$git_version"
    else
        pkgname="$tool"
        pkgver="$release_version"
    fi

    build_dir="$(mktemp -d "$tmp_root/${pkgname}.XXXXXXXX")"
    install -m 0644 "$repo_root/PKGBUILD" "$build_dir/PKGBUILD"
    if [[ "$(id -u)" -eq 0 ]]; then
        chown -R "$builder:$builder" "$build_dir"
    fi

    local -a makepkg_args=(-f --nodeps --noconfirm)
    if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]]; then
        makepkg_args+=(--sign)
    fi

    echo "[build] $pkgname $pkgver (Arch $build_arch)"
    if [[ "$(id -u)" -eq 0 ]]; then
        runuser -u "$builder" -- env \
            SYNAPSE_REPO_ROOT="$repo_root" \
            SYNAPSE_TOOL="$tool" \
            SYNAPSE_CHANNEL="$channel" \
            SYNAPSE_PKGNAME="$pkgname" \
            SYNAPSE_PKGVER="$pkgver" \
            SYNAPSE_PKGREL="${SYNAPSE_PKGREL:-1}" \
            PKGDEST="$output_dir" \
            GPGKEY="${REPO_SIGNING_KEY_ID:-}" \
            bash -c 'cd "$1" && shift && exec "$@"' bash "$build_dir" \
            makepkg --config /etc/makepkg.conf "${makepkg_args[@]}"
    else
        (cd "$build_dir" && env \
            SYNAPSE_REPO_ROOT="$repo_root" \
            SYNAPSE_TOOL="$tool" \
            SYNAPSE_CHANNEL="$channel" \
            SYNAPSE_PKGNAME="$pkgname" \
            SYNAPSE_PKGVER="$pkgver" \
            SYNAPSE_PKGREL="${SYNAPSE_PKGREL:-1}" \
            PKGDEST="$output_dir" \
            GPGKEY="${REPO_SIGNING_KEY_ID:-}" \
            makepkg --config /etc/makepkg.conf "${makepkg_args[@]}")
    fi
}

for tool in "${tool_names[@]}"; do
    if [[ -n "$release_version" ]]; then
        build_one "$tool" release
    fi
    build_one "$tool" git
done

if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]]; then
    if [[ "$(id -u)" -eq 0 ]]; then
        runuser -u "$builder" -- gpg --armor --export "$REPO_SIGNING_KEY_ID" > "$repo_root/output/repo-key.asc"
    else
        gpg --armor --export "$REPO_SIGNING_KEY_ID" > "$repo_root/output/repo-key.asc"
    fi
fi

echo "Built packages are in: $output_dir"
