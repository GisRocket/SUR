#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
while IFS= read -r tool; do
    [[ -n "$tool" ]] || continue
    _tool="$tool"
    pkgdesc=""
    depends=()
    makedepends=()
    checkdepends=()
    optdepends=()
    provides=()
    conflicts=()
    # shellcheck source=../packaging/metadata.sh
    source "$repo_root/packaging/metadata.sh"
    printf '%s\n' "${makedepends[@]}" "${checkdepends[@]}"
done < "$repo_root/packaging/tools.list" | sed '/^[[:space:]]*$/d' | sort -u
