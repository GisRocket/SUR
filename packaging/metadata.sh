pkgdesc='Synapse Linux utility'
depends=()
makedepends=()
checkdepends=()
optdepends=()
provides=()
conflicts=()

case "$_tool" in
  synapse-tweaks)
    pkgdesc='CLI management for Synapse livepatches and Secure Boot'
    depends=('bash' 'coreutils' 'findutils' 'gawk' 'grep' 'kmod' 'systemd' 'pacman')
    optdepends=(
      'efibootmgr: create and manage a Secure Boot UEFI entry'
      'grub: create the signed GRUB image'
      'mokutil: inspect firmware Secure Boot and enroll a MOK key'
      'openssl: create the local MOK key pair'
      'sbsigntools: sign and verify kernels, GRUB, and livepatch modules'
      'shim-signed: Microsoft-signed shim for Secure Boot'
    )
    ;;
  synapse-tweaks-qt)
    pkgdesc='Qt desktop interface for Synapse Tweaks and Secure Boot'
    depends=('synapse-tweaks' 'polkit' 'python-pyqt6')
    ;;
  synapse-run)
    pkgdesc='Qt command launcher for KDE Plasma'
    depends=('python' 'python-pyqt6' 'qt6-base' 'dolphin' 'konsole' 'polkit')
    ;;
  synapse-shutdown)
    pkgdesc='KDE Plasma shutdown dialog and KWin desktop shortcut'
    depends=('python' 'pyside6' 'qt6-base' 'plasma-workspace')
    ;;
  synapse-oobe)
    pkgdesc='Synapse first-boot setup wizard'
    depends=('python' 'python-pyqt6' 'pacman-contrib')
    optdepends=('snapper: configure snapshot protection')
    ;;
  synapse-audio-autoconfig)
    pkgdesc='PipeWire audio profile recovery helper'
    depends=('python' 'pipewire' 'wireplumber' 'systemd')
    ;;
  synapse-biometric-settings)
    pkgdesc='Qt setup interface for fingerprint and IR face login'
    depends=('python' 'python-pyqt6' 'polkit')
    optdepends=('fprintd: fingerprint enrollment' 'howdy: IR face enrollment')
    ;;
  synapse-control-center)
    pkgdesc='Synapse Plasma control-center shortcut helper'
    depends=('bash' 'plasma-workspace' 'xdotool')
    ;;
  synapse-zram-pressure)
    pkgdesc='Memory-pressure zram activation helper for Synapse Linux'
    depends=('bash' 'kmod' 'systemd' 'util-linux')
    ;;
  synapse-select-cachyos-repo)
    pkgdesc='Reports x86-64-v3 CPU support for Synapse build profiles'
    depends=('bash' 'grep')
    ;;
  choose-mirror)
    pkgdesc='HTTPS Arch mirror ranking helper'
    depends=('bash' 'reflector')
    ;;
  *)
    printf 'Unknown tool metadata: %s\n' "$_tool" >&2
    return 1
    ;;
esac
