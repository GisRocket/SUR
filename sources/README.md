# Copied tool sources

These directories are source snapshots copied from Synapse-Linux when this repository template was prepared. Each
package uses the same snapshot to build its stable and `-git` package variant.

| Source directory | Original project path | Published as |
| --- | --- | --- |
| `synapse-tweaks/` | `installer-assets/airootfs/usr/local/bin/` and matching hooks/units | `synapse-tweaks`, `synapse-tweaks-git` |
| `synapse-tweaks-qt/` | `installer-assets/airootfs/usr/local/bin/` and `usr/share/applications/` | `synapse-tweaks-qt`, `synapse-tweaks-qt-git` |
| `synapse-run/` | `Synapse-Run/` | `synapse-run`, `synapse-run-git` |
| `synapse-shutdown/` | `synapse-shutdown/` | `synapse-shutdown`, `synapse-shutdown-git` |
| `synapse-oobe/` | `oobe/` | `synapse-oobe`, `synapse-oobe-git` |
| `synapse-audio-autoconfig/` | `scripts/` | `synapse-audio-autoconfig`, `synapse-audio-autoconfig-git` |
| `synapse-biometric-settings/` | `scripts/` | `synapse-biometric-settings`, `synapse-biometric-settings-git` |
| `synapse-control-center/` | `installer-assets/airootfs/usr/local/bin/` | `synapse-control-center`, `synapse-control-center-git` |
| `synapse-zram-pressure/` | `installer-assets/airootfs/usr/local/sbin/` and systemd units | `synapse-zram-pressure`, `synapse-zram-pressure-git` |
| `synapse-select-cachyos-repo/` | `installer-assets/airootfs/usr/local/bin/` | `synapse-select-cachyos-repo`, `synapse-select-cachyos-repo-git` |
| `choose-mirror/` | `installer-assets/airootfs/usr/local/bin/` | `choose-mirror`, `choose-mirror-git` |
| `synapse-installer/` | `installer-assets/airootfs/usr/local/bin/` | Source-only ISO integration tool |
| `synapse-live-setup/` | `installer-assets/airootfs/usr/local/bin/` and systemd unit | Source-only live-ISO integration tool |

`synapse-oobe-cleanup` is kept in the source snapshot but deliberately not installed by the general OOBE package; it
removes the first-boot application and its launch files as part of the ISO-specific first-boot lifecycle.
