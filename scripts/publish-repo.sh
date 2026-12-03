#!/usr/bin/env bash
set -Eeuo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
packages_dir="$repo_root/output/packages"
repository_url="${GITHUB_REPOSITORY:-}"
token="${GH_TOKEN:-}"
[[ -n "$repository_url" && -n "$token" ]] || {
    echo "Set GITHUB_REPOSITORY and GH_TOKEN (a contents:write token)." >&2
    exit 2
}
compgen -G "$packages_dir/*.pkg.tar.zst" >/dev/null || {
    echo "No Arch package files found in $packages_dir" >&2
    exit 1
}

command -v repo-add >/dev/null 2>&1 || { echo "Install pacman-contrib (repo-add)." >&2; exit 1; }
if [[ -n "${REPO_SIGNING_KEY_ID:-}" && ! "${REPO_SIGNING_KEY_ID}" =~ ^[[:xdigit:]]{16,64}$ ]]; then
    echo "REPO_SIGNING_KEY_ID must be the full hexadecimal GPG fingerprint (16 to 64 characters)." >&2
    exit 2
fi
if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]] && ! gpg --batch --list-secret-keys "$REPO_SIGNING_KEY_ID" >/dev/null 2>&1; then
    echo "Repository signing key $REPO_SIGNING_KEY_ID is not available in this GPG keyring." >&2
    exit 1
fi
work_dir="$(mktemp -d "${TMPDIR:-/tmp}/synapse-gh-pages.XXXXXXXX")"
trap 'rm -rf -- "$work_dir"' EXIT
public_dir="$work_dir/public"
mkdir -p "$public_dir"
git -C "$public_dir" init -q
git -C "$public_dir" remote add origin "https://x-access-token:${token}@github.com/${repository_url}.git"

if git -C "$public_dir" ls-remote --exit-code origin refs/heads/gh-pages >/dev/null 2>&1; then
    git -C "$public_dir" fetch --depth=1 origin gh-pages
    git -C "$public_dir" checkout -q -B gh-pages FETCH_HEAD
else
    git -C "$public_dir" checkout -q --orphan gh-pages
fi

for arch in x86_64 aarch64; do
    arch_repo_dir="$public_dir/repo/$arch"
    install -d -m 0755 "$arch_repo_dir"

    for package_file in "$packages_dir"/*.pkg.tar.zst; do
        package_name="$(pacman -Qp --quiet "$package_file")"
        package_arch="$(bsdtar -xOf "$package_file" .PKGINFO | awk -F ' = ' '$1 == "arch" { print $2; exit }')"
        [[ -n "$package_name" && -n "$package_arch" ]] || {
            echo "Could not read package metadata from $package_file" >&2
            exit 1
        }
        [[ "$package_name" =~ ^[A-Za-z0-9@._+-]+$ ]] || {
            echo "Invalid package name in $package_file" >&2
            exit 1
        }
        if [[ "$package_arch" != any && "$package_arch" != "$arch" ]]; then
            continue
        fi
        for old_file in "$arch_repo_dir/$package_name"-*.pkg.tar.zst*; do
            [[ -e "$old_file" ]] || continue
            rm -f -- "$old_file"
        done
        cp -f "$package_file" "$arch_repo_dir/"
        [[ ! -f "$package_file.sig" ]] || cp -f "$package_file.sig" "$arch_repo_dir/"
    done

    package_files=("$arch_repo_dir"/*.pkg.tar.zst)
    ((${#package_files[@]})) || {
        echo "No compatible packages found for $arch." >&2
        exit 1
    }

    # Rebuild both names so old synapse.db files are removed during migration to sur.db.
    for db_name in sur synapse; do
        rm -f -- \
            "$arch_repo_dir/$db_name.db" \
            "$arch_repo_dir/$db_name.db.sig" \
            "$arch_repo_dir/$db_name.db.tar.gz" \
            "$arch_repo_dir/$db_name.db.tar.gz.sig" \
            "$arch_repo_dir/$db_name.files" \
            "$arch_repo_dir/$db_name.files.sig" \
            "$arch_repo_dir/$db_name.files.tar.gz" \
            "$arch_repo_dir/$db_name.files.tar.gz.sig"
    done

    if [[ -f "$repo_root/output/repo-key.asc" ]]; then
        install -d -m 0755 "$arch_repo_dir/keyring"
        cp -f "$repo_root/output/repo-key.asc" "$arch_repo_dir/keyring/synapse-repo.gpg"
        gpg --batch --with-colons --show-keys "$repo_root/output/repo-key.asc" |
            awk -F: '$1 == "fpr" { print $10; exit }' > "$arch_repo_dir/keyring/synapse-repo.gpg.fingerprint"
        chmod 0644 \
            "$arch_repo_dir/keyring/synapse-repo.gpg" \
            "$arch_repo_dir/keyring/synapse-repo.gpg.fingerprint"
    else
        rm -f -- \
            "$arch_repo_dir/keyring/synapse-repo.gpg" \
            "$arch_repo_dir/keyring/synapse-repo.gpg.fingerprint"
    fi

    if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]]; then
        repo-add --sign --key "$REPO_SIGNING_KEY_ID" \
            "$arch_repo_dir/sur.db.tar.gz" "${package_files[@]}"
    else
        repo-add "$arch_repo_dir/sur.db.tar.gz" "${package_files[@]}"
    fi

    # repo-add creates symlinks; GitHub Pages does not serve them reliably.
    for database_entry in sur.db sur.db.sig sur.files sur.files.sig; do
        database_path="$arch_repo_dir/$database_entry"
        if [[ -L "$database_path" ]]; then
            cp -L -- "$database_path" "$database_path.tmp"
            mv -f -- "$database_path.tmp" "$database_path"
        fi
    done
done

cat > "$public_dir/index.html" <<'EOF'
<!doctype html>
<html lang="en"><meta charset="utf-8"><title>Synapse Linux Arch repository</title>
<h1>Synapse Linux Arch repository</h1>
<p>Pacman packages are available for <code>x86_64</code> and <code>aarch64</code>.</p>
<p>See the source repository README for repository setup and signing instructions.</p>
</html>
EOF

# This branch serves packages and repository metadata as static files; skip Jekyll processing.
: > "$public_dir/.nojekyll"

git -C "$public_dir" config user.name "github-actions[bot]"
git -C "$public_dir" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
orphan_branch="publish-${GITHUB_RUN_ID:-local}-$$"
git -C "$public_dir" checkout -q --orphan "$orphan_branch"
git -C "$public_dir" add -A
if git -C "$public_dir" diff --cached --quiet; then
    echo "Published package database is already current."
    exit 0
fi
git -C "$public_dir" commit -m "Publish Arch package repository"
git -C "$public_dir" push --force origin "HEAD:gh-pages"
echo "Published: https://${GITHUB_REPOSITORY%%/*}.github.io/${GITHUB_REPOSITORY#*/}/repo/{x86_64,aarch64}"
