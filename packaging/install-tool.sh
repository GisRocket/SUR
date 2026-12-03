#!/usr/bin/env bash
set -euo pipefail

tool="$1"
pkgdir="$2"
src="$3"
pkgname="$4"
license_file="$5"
built_dir="${6:-}"

install_exec() { install -Dm0755 "$1" "$pkgdir$2"; }
install_data() { install -Dm0644 "$1" "$pkgdir$2"; }
install_desktop() { install_data "$1" "/usr/share/applications/$2"; }
install_license() { install_data "$license_file" "/usr/share/licenses/$pkgname/LICENSE"; }

case "$tool" in
  synapse-tweaks)
    install_exec "$src/synapse-kpatch" /usr/bin/synapse-tweaks
    ln -s synapse-tweaks "$pkgdir/usr/bin/synapse-kpatch"
    install_exec "$src/synapse-secureboot" /usr/bin/synapse-secureboot
    install_data "$src/95-synapse-secureboot.hook" /usr/share/libalpm/hooks/95-synapse-secureboot.hook
    install_data "$src/96-synapse-secureboot-grub.hook" /usr/share/libalpm/hooks/96-synapse-secureboot-grub.hook
    install_data "$src/97-synapse-livepatch.hook" /usr/share/libalpm/hooks/97-synapse-livepatch.hook
    install_data "$src/synapse-kpatch-autoload.service" /usr/lib/systemd/system/synapse-kpatch-autoload.service
    ;;
  synapse-tweaks-qt)
    install_exec "$src/synapse-tweaks-qt" /usr/bin/synapse-tweaks-qt
    install_exec "$src/synapse-tweaks-qt-helper" /usr/lib/synapse-tweaks-qt/synapse-tweaks-qt-helper
    install_desktop "$src/synapse-tweaks.desktop" synapse-tweaks.desktop
    install_data "$src/synapse-tweaks.svg" /usr/share/icons/hicolor/scalable/apps/synapse-tweaks.svg
    ;;
  synapse-run)
    install_exec "$src/synapse-run" /usr/bin/synapse-run
    install_desktop "$src/synapse-run.desktop" synapse-run.desktop
    install_data "$src/org.gisrocket.synapse_run.metainfo.xml" /usr/share/metainfo/org.gisrocket.synapse_run.metainfo.xml
    ;;
  synapse-shutdown)
    install -d "$pkgdir/usr/bin" "$pkgdir/usr/lib/synapse-shutdown" \
      "$pkgdir/usr/share/applications" "$pkgdir/usr/share/kwin/scripts/synapse-shutdown"
    install_data "$src/main.py" /usr/lib/synapse-shutdown/main.py
    cp -a "$src/kwin-script/." "$pkgdir/usr/share/kwin/scripts/synapse-shutdown/"
    cat > "$pkgdir/usr/bin/synapse-shutdown" <<'EOF'
#!/usr/bin/env bash
exec /usr/bin/python3 /usr/lib/synapse-shutdown/main.py "$@"
EOF
    chmod 0755 "$pkgdir/usr/bin/synapse-shutdown"
    install_desktop "$src/synapse-shutdown.desktop" synapse-shutdown.desktop
    ;;
  synapse-oobe)
    install_exec "$src/synapse-oobe.py" /usr/bin/synapse-oobe
    install_desktop "$src/synapse-oobe.desktop" synapse-oobe.desktop
    ;;
  synapse-audio-autoconfig)
    install_exec "$src/synapse-audio-autoconfig" /usr/bin/synapse-audio-autoconfig
    install -d "$pkgdir/usr/lib/systemd/system"
    sed 's#/usr/local/bin/synapse-audio-autoconfig#/usr/bin/synapse-audio-autoconfig#' \
      "$src/synapse-audio-autoconfig.service" > "$pkgdir/usr/lib/systemd/system/synapse-audio-autoconfig.service"
    chmod 0644 "$pkgdir/usr/lib/systemd/system/synapse-audio-autoconfig.service"
    ;;
  synapse-biometric-settings)
    install_exec "$src/synapse-biometric-settings" /usr/bin/synapse-biometric-settings
    install -d "$pkgdir/usr/share/applications"
    sed 's#/usr/local/bin/synapse-biometric-settings#/usr/bin/synapse-biometric-settings#' \
      "$src/synapse-biometric-settings.desktop" > "$pkgdir/usr/share/applications/synapse-biometric-settings.desktop"
    chmod 0644 "$pkgdir/usr/share/applications/synapse-biometric-settings.desktop"
    ;;
  synapse-control-center)
    install_exec "$src/synapse-control-center" /usr/bin/synapse-control-center
    ;;
  synapse-zram-pressure)
    install_exec "$src/synapse-zram-pressure" /usr/bin/synapse-zram-pressure
    install -d "$pkgdir/usr/lib/systemd/system"
    sed 's#/usr/local/sbin/synapse-zram-pressure#/usr/bin/synapse-zram-pressure#' \
      "$src/synapse-zram-pressure.service" > "$pkgdir/usr/lib/systemd/system/synapse-zram-pressure.service"
    install_data "$src/synapse-zram-pressure.timer" /usr/lib/systemd/system/synapse-zram-pressure.timer
    chmod 0644 "$pkgdir/usr/lib/systemd/system/synapse-zram-pressure.service"
    ;;
  synapse-select-cachyos-repo)
    install_exec "$src/synapse-select-cachyos-repo" /usr/bin/synapse-select-cachyos-repo
    ;;
  choose-mirror)
    install_exec "$src/choose-mirror" /usr/bin/choose-mirror
    ;;
  *)
    printf 'No package installer for tool: %s\n' "$tool" >&2
    exit 1
    ;;
esac

install_license

# Native build recipes stage their output with DESTDIR into this directory.
if [[ -n "$built_dir" && -d "$built_dir" ]]; then
    cp -a "$built_dir/." "$pkgdir/"
fi
