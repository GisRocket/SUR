# SUR — Synapse User Repository

SUR is a pacman repository for Synapse Linux tools. This GitHub repository contains the package sources, Arch Linux
build scripts, and GitHub Actions workflow. Actions builds Arch packages and publishes the packages and matching
`sur.db` database for `x86_64` and `aarch64` to the `gh-pages` branch for GitHub Pages.

- Source repository: <https://github.com/GisRocket/SUR>
- Pacman repositories: [x86_64](https://gisrocket.github.io/SUR/repo/x86_64) · [aarch64](https://gisrocket.github.io/SUR/repo/aarch64)

## Repository layout

- `sources/` — source snapshots used to build the packages. These are the maintained package inputs in this repo.
- `packaging/tools.list` — tools included in builds.
- `packaging/metadata.sh` — runtime and optional dependencies for each package.
- `PKGBUILD` and `packaging/install-tool.sh` — shared Arch package builder and installation rules.
- `scripts/` — local build, dependency listing, and repository publication scripts.
- `.github/workflows/build-pacman-repo.yml` — automated package build and publication workflow.

The ISO-only `synapse-installer` and `synapse-live-setup` source snapshots are included for reference, but are not
general Arch packages because they depend on the Synapse live installer environment. The OOBE package does not
enable its first-boot service. Audio and zram service units are installed disabled.

Current packages contain shell, Python, and desktop data files, so their PKGBUILD correctly marks them `arch=('any')`.
The same package archives are listed in both architecture-specific repository paths; there are no native binaries to
compile separately at this time. If a tool adds compiled binaries, its package metadata and build recipe should declare
the supported architecture and build on a native runner for that architecture.

## GitHub setup

1. Push this repository to GitHub on the `main` or `master` branch. Pushes build the `-git` packages. A tag such as
   `v1.2.3` builds stable packages at version `1.2.3` as well.
2. In **Settings → Pages**, select deployment from the `gh-pages` branch and `/` directory.
3. In **Settings → Actions → General**, allow GitHub Actions to write repository contents. The publishing job needs
   the `contents: write` permission to update `gh-pages`.
4. Create a dedicated GPG signing key and add its Actions secrets described below. Builds without the signing key
   secrets publish unsigned packages, which will not work with the signed pacman configuration below.
5. Push to `main` or `master` to build and publish. After the first successful workflow run, configure pacman as
   described under **Add SUR to pacman**.

### GPG signing key

Use a dedicated key for SUR. On your trusted computer, run:

```sh
gpg --full-generate-key
```

For the prompts, choose **ECC (sign only)** and the **Ed25519** curve. Set validity to `0` if you want no expiry.
Store the private key only as GitHub Actions secrets and keep an offline backup. Record the full fingerprint:

```sh
gpg --list-secret-keys --keyid-format long
gpg --fingerprint YOUR_EMAIL
```

Add the private key directly to GitHub Actions; this command does not print it to the terminal. Add the private key
and fingerprint under **Settings → Secrets and variables → Actions**:

```sh
gpg --armor --export-secret-keys YOUR_FULL_FINGERPRINT | gh secret set REPO_SIGNING_PRIVATE_KEY
gh secret set REPO_SIGNING_KEY_ID --body YOUR_FULL_FINGERPRINT
```

If the private key has a passphrase, add it without putting it in shell history:

```sh
read -rsp 'GPG passphrase: ' GPG_KEY_PASSPHRASE; printf '\n'
printf '%s' "$GPG_KEY_PASSPHRASE" | gh secret set REPO_SIGNING_KEY_PASSPHRASE
unset GPG_KEY_PASSPHRASE
```

`REPO_SIGNING_PRIVATE_KEY` contains the armored private key. `REPO_SIGNING_KEY_ID` contains its full fingerprint.
`REPO_SIGNING_KEY_PASSPHRASE` is optional and is needed only for a protected key. The workflow imports the key into a
temporary GPG keyring, signs every package and the pacman database, then publishes the public key and its fingerprint
under `repo/x86_64/keyring/`. Never commit the private key or put it in the public repository. Without the offline
backup, you cannot continue signing as the same key.

Verify the fingerprint through a separate trusted channel before trusting the key. The copy hosted beside the public
key is useful for convenience, but should not be the only way you verify the key.

## Add SUR to pacman

After the first successful signed build, initialize pacman's keyring if needed, fetch SUR's public key and fingerprint,
and compare that fingerprint with the one you recorded when creating the key. Only continue if the values match. The
published key is at <https://gisrocket.github.io/SUR/repo/x86_64/keyring/synapse-repo.gpg>:

```sh
sudo pacman-key --init  # only if the keyring has not been initialized yet
curl -fsSLo /tmp/sur-repo.gpg https://gisrocket.github.io/SUR/repo/x86_64/keyring/synapse-repo.gpg
curl -fsSLo /tmp/sur-repo.fingerprint \
  https://gisrocket.github.io/SUR/repo/x86_64/keyring/synapse-repo.gpg.fingerprint
gpg --show-keys --with-fingerprint /tmp/sur-repo.gpg
cat /tmp/sur-repo.fingerprint
```

Import the key into **pacman's own keyring** and locally trust it on this computer:

```sh
sudo pacman-key --add /tmp/sur-repo.gpg
sudo pacman-key --lsign-key YOUR_FULL_FINGERPRINT
```

For a quick setup, you can import the downloaded public key and locally sign it with:

```sh
sudo pacman-key --add /tmp/sur-repo.gpg
sudo pacman-key --lsign-key 192A3367F4F02B99204BC9488304022AFFA19E80
```

Use the quick setup only after confirming that the fingerprint shown above matches the trusted fingerprint for SUR.
It uses the same downloaded file, `/tmp/sur-repo.gpg`.

Add this section to `/etc/pacman.conf`:

```ini
[sur]
SigLevel = Required TrustedOnly
Server = https://gisrocket.github.io/SUR/repo/$arch
```

Refresh package databases and install tools:

```sh
sudo pacman -Syu synapse-tweaks-git synapse-tweaks-qt-git
```

Pacman verifies the signed repository database and package archives against the key in its keyring. Inspect or remove
the key later with `sudo pacman-key --finger YOUR_FULL_FINGERPRINT` or
`sudo pacman-key --delete YOUR_FULL_FINGERPRINT`.

## Builds and updates

- A push to `main` or `master` builds the latest `-git` package for each name in `packaging/tools.list`.
- A tag such as `v1.2.3` builds both stable packages at version `1.2.3` and the current `-git` packages.
- Stable and `-git` packages provide the same tool and conflict with each other, so install one channel at a time.
- The workflow builds the architecture-independent packages in `archlinux:base-devel`, creates a `sur.db` database
  with `repo-add`, signs the packages and database when the GPG secrets are configured, and publishes the packages
  and database under both `x86_64` and `aarch64` paths on `gh-pages`.
- `gh-pages` contains generated output. Keep source, package metadata, and workflow changes on `main` or `master`; the
  publisher replaces `gh-pages` with the current package set.

To update a tool, edit its snapshot in `sources/` and adjust `packaging/metadata.sh` or `packaging/install-tool.sh` if
its dependencies or installed files changed. To package another tool, add its source snapshot, package installation
case, dependency metadata, and name to `packaging/tools.list`. For a compiled tool, add an executable
`packaging/build/TOOL_NAME.sh` which accepts source and destination directories; declare its build dependencies in
`makedepends` in `packaging/metadata.sh`.

## Build locally

On an x86_64 or aarch64 Arch Linux system with `base-devel`, run from the repository root:

```sh
./scripts/build-repo.sh --git-only
./scripts/build-repo.sh --release 1.2.3
```

To sign a local build, import the signing key into the current user's GPG keyring and set the full fingerprint:

```sh
export REPO_SIGNING_KEY_ID=YOUR_FULL_FINGERPRINT
./scripts/build-repo.sh --git-only
```

The resulting package files are in `output/packages/`. Do not commit the output directory or private signing key.
