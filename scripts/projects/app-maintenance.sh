#!/usr/bin/env bash
# Prepared 2026-12-14. Preview by default; --apply performs the uninstall.
# Run as your normal desktop user, not with sudo. Individual system operations
# request sudo themselves. No explicit deletion of app data or VPN configs.
# No purge, autoremove, Flatpak --unused, or Flatpak --delete-data is used.
# Accepted exception: WARP's package hooks delete its registration/state, logs,
# and GUI data even with apt remove. No backup is made; re-enrollment may be needed.
#
# Preserved: ChatGPT, Chrome, Slack, VS Code, SSH server, Docker, Git,
# PostgreSQL, terminal tools (including Neovim and Ptyxis), input methods,
# Postman, RustDesk, DBeaver, and every JetBrains app.
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash app-maintenance.sh [--preview | --apply]

  --preview  Show installed targets and validate the APT removal plan (default).
  --apply    Uninstall only the allowlisted apps below.

Targets: Sublime Text, WireGuard, Cloudflare WARP, DBX, Desktop Plus,
         Mission Center, and the known PhotoCraft AppImage installation.

Run as your normal desktop user. Does not explicitly delete personal app data.
Exception: WARP's own uninstaller clears its registration/state and GUI data.
No backup is made. Reinstalling WARP may require signing in/enrolling again.
Removing WireGuard and WARP can interrupt connections using those VPNs.
HELP
}

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

mode=preview
if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:---preview}" in
    --preview) ;;
    --apply) mode=apply ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

(( EUID != 0 )) || die 'Run as your normal desktop user, without sudo.'
[[ ${HOME:-} == /* && $HOME != / ]] || die 'HOME must be an absolute user home directory.'

# Exact package allowlist. Both WireGuard packages are needed to remove its tools.
apt_targets=(sublime-text wireguard wireguard-tools cloudflare-warp)
# Ptyxis is deliberately excluded because terminal tools are being kept.
flatpak_targets=(
    com.dbxio.dbx
    org.desktop_plus.desktop-plus
    io.missioncenter.MissionCenter
)

apt_installed=()
for package in "${apt_targets[@]}"; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true) == installed ]]; then
        apt_installed+=("$package")
    fi
done

# Check both Flatpak installation scopes. No runtime or unrelated app cleanup.
flatpak_system=()
flatpak_user=()
if command -v flatpak >/dev/null 2>&1; then
    for app in "${flatpak_targets[@]}"; do
        if flatpak info --system "$app" >/dev/null 2>&1; then
            flatpak_system+=("$app")
        fi
        if flatpak info --user "$app" >/dev/null 2>&1; then
            flatpak_user+=("$app")
        fi
    done
fi

# Only the known PhotoCraft binary, launcher, and app-specific icons are removed.
# Do not recursively delete user directories or touch PhotoCraft project files.
photocraft_candidates=(
    "$HOME/Downloads/photocraft-0.17.0-linux-x86_64.AppImage"
    "$HOME/.local/share/applications/ai.storyteller.photocraft.desktop"
)
for size in 16x16 24x24 32x32 48x48 64x64 128x128 256x256 512x512; do
    photocraft_candidates+=("$HOME/.local/share/icons/hicolor/$size/apps/ai.storyteller.photocraft.png")
done
photocraft_candidates+=("$HOME/.local/share/icons/hicolor/scalable/apps/ai.storyteller.photocraft.svg")
photocraft_files=()
for file in "${photocraft_candidates[@]}"; do
    if [[ -f $file || -L $file ]]; then photocraft_files+=("$file"); fi
done

printf 'Mode: %s\n' "$mode"
printf '\nInstalled APT targets:\n'
if (( ${#apt_installed[@]} )); then printf '  %s\n' "${apt_installed[@]}"; else printf '  None\n'; fi
printf '\nInstalled system Flatpak targets:\n'
if (( ${#flatpak_system[@]} )); then printf '  %s\n' "${flatpak_system[@]}"; else printf '  None\n'; fi
printf '\nInstalled user Flatpak targets:\n'
if (( ${#flatpak_user[@]} )); then printf '  %s\n' "${flatpak_user[@]}"; else printf '  None\n'; fi
printf '\nPhotoCraft app files to remove:\n'
if (( ${#photocraft_files[@]} )); then printf '  %s\n' "${photocraft_files[@]}"; else printf '  None\n'; fi
for package in "${apt_installed[@]}"; do
    if [[ $package == cloudflare-warp ]]; then
        printf '\nWARP exception: its package hooks clear saved registration/state and GUI data. No backup will be made.\n'
    fi
done

# Refuse the entire operation if APT would also remove any other package.
# APT simulation is read-only and happens before any actual uninstall.
if (( ${#apt_installed[@]} )); then
    printf '\nChecking the APT removal plan...\n'
    if ! apt_plan=$(LC_ALL=C apt-get --simulate --no-auto-remove remove "${apt_installed[@]}" 2>&1); then
        printf '%s\n' "$apt_plan" >&2
        die 'APT could not produce a removal plan. Nothing has been uninstalled.'
    fi
    mapfile -t planned_removals < <(awk '/^(Remv|Purg) / {print $2}' <<< "$apt_plan")
    (( ${#planned_removals[@]} )) || die 'APT returned an empty removal plan. Nothing has been uninstalled.'
    for package in "${planned_removals[@]}"; do
        case "${package%%:*}" in
            sublime-text|wireguard|wireguard-tools|cloudflare-warp) ;;
            *) die "APT would also remove $package. Refusing; nothing has been uninstalled." ;;
        esac
    done
    printf '  Allowed removals: %s\n' "${planned_removals[*]}"
fi

if [[ $mode == preview ]]; then
    printf '\nPreview complete. Nothing has been changed. Use --apply to uninstall.\n'
    exit 0
fi

if (( ${#apt_installed[@]} || ${#flatpak_system[@]} )); then
    command -v sudo >/dev/null 2>&1 || die 'sudo is required for system app removal.'
    sudo -v
fi

if (( ${#apt_installed[@]} )); then
    sudo apt-get --yes --no-auto-remove remove "${apt_installed[@]}"
fi
for app in "${flatpak_system[@]}"; do
    sudo flatpak uninstall --system --noninteractive "$app"
done
for app in "${flatpak_user[@]}"; do
    flatpak uninstall --user --noninteractive "$app"
done
if (( ${#photocraft_files[@]} )); then
    rm -f -- "${photocraft_files[@]}"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$HOME/.local/share/applications" || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache --force --ignore-theme-index "$HOME/.local/share/icons/hicolor" || true
    fi
fi

printf '\nUninstall complete. No purge, autoremove, or explicit app-data deletion was performed.\n'
printf 'WARP is the accepted exception: its own package hooks clear saved state when removed.\n'
