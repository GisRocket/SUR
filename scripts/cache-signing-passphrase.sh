#!/usr/bin/env bash
set -Eeuo pipefail

key_id="${REPO_SIGNING_KEY_ID:?REPO_SIGNING_KEY_ID is required}"
passphrase="$(cat)"
[[ -n "$passphrase" ]] || { echo "Signing passphrase is empty." >&2; exit 1; }

gnupg_home="$(gpgconf --list-dirs homedir)"
install -d -m 0700 "$gnupg_home"
printf '%s\n' allow-preset-passphrase >> "$gnupg_home/gpg-agent.conf"
chmod 0600 "$gnupg_home/gpg-agent.conf"
gpgconf --kill gpg-agent >/dev/null 2>&1 || true
gpgconf --launch gpg-agent >/dev/null

keygrip="$(gpg --batch --with-colons --with-keygrip --list-secret-keys "$key_id" |
    awk -F: '$1 == "grp" { print $10; exit }')"
[[ -n "$keygrip" ]] || { echo "Could not find GPG keygrip for $key_id." >&2; exit 1; }

preset_program="$(gpgconf --list-dirs libexecdir)/gpg-preset-passphrase"
[[ -x "$preset_program" ]] || { echo "Missing $preset_program." >&2; exit 1; }
printf '%s' "$passphrase" | "$preset_program" --preset "$keygrip"
unset passphrase
