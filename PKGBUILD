# Internal PKGBUILD template for the private Synapse package repository.
# Build through scripts/build-repo.sh; sources come from this repository's sources/ tree.
pkgname="${SYNAPSE_PKGNAME:?SYNAPSE_PKGNAME is required}"
pkgver="${SYNAPSE_PKGVER:?SYNAPSE_PKGVER is required}"
pkgrel="${SYNAPSE_PKGREL:-1}"
arch=('any')
url='https://github.com/GisRocket/Synapse-Linux'
license=('GPL-3.0-or-later')
depends=()
makedepends=()
checkdepends=()
optdepends=()
provides=()
conflicts=()
source=()
sha256sums=()

_repo_root="${SYNAPSE_REPO_ROOT:?SYNAPSE_REPO_ROOT is required}"
_tool="${SYNAPSE_TOOL:?SYNAPSE_TOOL is required}"
_channel="${SYNAPSE_CHANNEL:?SYNAPSE_CHANNEL is required}"
. "$_repo_root/packaging/metadata.sh"

if [[ "$_channel" == git ]]; then
  provides+=("$_tool=$pkgver")
  conflicts+=("$_tool")
else
  conflicts+=("$_tool-git")
fi

build() {
  local recipe="$_repo_root/packaging/build/$_tool.sh"
  [[ ! -x "$recipe" ]] || "$recipe" "$_repo_root/sources/$_tool" "$srcdir/build"
}

package() {
  "$_repo_root/packaging/install-tool.sh" "$_tool" "$pkgdir" \
    "$_repo_root/sources/$_tool" "$pkgname" "$_repo_root/LICENSE" "$srcdir/build"
}
