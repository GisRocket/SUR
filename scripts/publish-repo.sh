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

install -d -m 0755 "$public_dir/repo/x86_64"
for package_file in "$packages_dir"/*.pkg.tar.zst; do
    package_name="$(pacman -Qp --quiet "$package_file")"
    [[ -n "$package_name" ]] || {
        echo "Could not read package name from $package_file" >&2
        exit 1
    }
    [[ "$package_name" =~ ^[A-Za-z0-9@._+-]+$ ]] || {
        echo "Invalid package name in $package_file" >&2
        exit 1
    }
    for old_file in "$public_dir/repo/x86_64/$package_name"-*.pkg.tar.zst*; do
        [[ -e "$old_file" ]] || continue
        rm -f -- "$old_file"
    done
    cp -f "$package_file" "$public_dir/repo/x86_64/"
    [[ ! -f "$package_file.sig" ]] || cp -f "$package_file.sig" "$public_dir/repo/x86_64/"
done

# Rebuild the database from the current package set so stale versions disappear.
rm -f -- \
    "$public_dir/repo/x86_64/synapse.db" \
    "$public_dir/repo/x86_64/synapse.db.tar.gz" \
    "$public_dir/repo/x86_64/synapse.db.tar.gz.sig" \
    "$public_dir/repo/x86_64/synapse.files" \
    "$public_dir/repo/x86_64/synapse.files.tar.gz" \
    "$public_dir/repo/x86_64/synapse.files.tar.gz.sig"

if [[ -f "$repo_root/output/repo-key.asc" ]]; then
    install -d -m 0755 "$public_dir/repo/x86_64/keyring"
    cp -f "$repo_root/output/repo-key.asc" "$public_dir/repo/x86_64/keyring/synapse-repo.gpg"
    gpg --batch --with-colons --show-keys "$repo_root/output/repo-key.asc" |
        awk -F: '$1 == "fpr" { print $10; exit }' > "$public_dir/repo/x86_64/keyring/synapse-repo.gpg.fingerprint"
    chmod 0644 \
        "$public_dir/repo/x86_64/keyring/synapse-repo.gpg" \
        "$public_dir/repo/x86_64/keyring/synapse-repo.gpg.fingerprint"
else
    rm -f -- \
        "$public_dir/repo/x86_64/keyring/synapse-repo.gpg" \
        "$public_dir/repo/x86_64/keyring/synapse-repo.gpg.fingerprint"
fi

package_files=("$public_dir"/repo/x86_64/*.pkg.tar.zst)
if [[ -n "${REPO_SIGNING_KEY_ID:-}" ]]; then
    repo-add --sign --key "$REPO_SIGNING_KEY_ID" \
        "$public_dir/repo/x86_64/synapse.db.tar.gz" "${package_files[@]}"
else
    repo-add "$public_dir/repo/x86_64/synapse.db.tar.gz" "${package_files[@]}"
fi

cat > "$public_dir/index.html" <<'EOF'
<!doctype html>
<html lang="en"><meta charset="utf-8"><title>Synapse Linux Arch repository</title>
<h1>Synapse Linux Arch repository</h1>
<p>Pacman packages for x86_64 are in <code>/repo/x86_64</code>.</p>
<p>See the source repository README for repository setup and signing instructions.</p>
</html>
EOF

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
echo "Published: https://${GITHUB_REPOSITORY%%/*}.github.io/${GITHUB_REPOSITORY#*/}/repo/x86_64"
