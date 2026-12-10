#!/usr/bin/env bash
#
# Northstar OS 1.4 uninstall script.
# Takes Northstar OS off an Ubuntu 24.04 or 26.04 desktop and puts the standard Ubuntu
# look back. Run it from the kit folder, with sudo, in your own desktop session:
#
#     sudo ./northstar-uninstall.sh
#
# The script is safe to run again. Missing files and missing settings are ignored.
#
set -Eeuo pipefail
IFS=$'\n\t'

readonly NORTHSTAR_VERSION="1.4"
readonly KIT_DATE="2026-12-10"

readonly WALL_DEST="/usr/share/backgrounds/northstar"
readonly CACHE_DIR="/var/cache/northstar"
readonly LOGIN_FILE="/usr/share/gdm/dconf/92-northstar-wallpaper"
readonly LOGIN_LOGO="/usr/share/pixmaps/northstar-logo.png"
readonly PLY_DEST="/usr/share/plymouth/themes/northstar"
readonly GRUB_DEFAULTS="/etc/default/grub"
readonly GRUB_BACKUP="/etc/default/grub.northstar-backup"

# Extensions the setup script enabled itself.
readonly EXT_APPS_MENU="apps-menu@gnome-shell-extensions.gcampax.github.com"
readonly EXT_USER_THEME="user-theme@gnome-shell-extensions.gcampax.github.com"

readonly DOCK="org.gnome.shell.extensions.dash-to-dock"

WARNINGS=()

say()  { printf '  %s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
warn() { WARNINGS+=("$*"); printf '  WARNING: %s\n' "$*" >&2; }
fail() {
  printf '\nNORTHSTAR ERROR: %s\n' "$*" >&2
  printf 'Northstar OS stopped. Nothing else was changed.\n' >&2
  exit 1
}

# ---------------------------------------------------------------------------
# Checks
# ---------------------------------------------------------------------------
[[ ${EUID} -eq 0 ]] || fail "Run this script with sudo: sudo ./northstar-uninstall.sh"

TARGET_USER="${SUDO_USER:-}"
if [[ -z "${TARGET_USER}" || "${TARGET_USER}" == "root" ]]; then
  fail "Run this script with sudo from your own desktop account, like this: sudo ./northstar-uninstall.sh (do not use su)."
fi
id -u "${TARGET_USER}" >/dev/null 2>&1 || fail "User ${TARGET_USER} does not exist."

TARGET_UID="$(id -u "${TARGET_USER}")"
readonly TARGET_UID
TARGET_HOME="$(getent passwd "${TARGET_USER}" | cut -d: -f6)"
readonly TARGET_HOME
[[ -d "${TARGET_HOME}" ]] || fail "Home folder of ${TARGET_USER} not found."

readonly RUNTIME_DIR="/run/user/${TARGET_UID}"
HAVE_SESSION="no"
if [[ -S "${RUNTIME_DIR}/bus" ]]; then
  HAVE_SESSION="yes"
fi
readonly HAVE_SESSION

readonly THEMES_DIR="${TARGET_HOME}/.themes"
readonly ICONS_DIR="${TARGET_HOME}/.local/share/icons"
readonly GTK4_DIR="${TARGET_HOME}/.config/gtk-4.0"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
as_user() {
  if [[ "${HAVE_SESSION}" != "yes" ]]; then
    return 1
  fi
  runuser -u "${TARGET_USER}" -- env \
    HOME="${TARGET_HOME}" \
    USER="${TARGET_USER}" \
    LOGNAME="${TARGET_USER}" \
    XDG_RUNTIME_DIR="${RUNTIME_DIR}" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=${RUNTIME_DIR}/bus" \
    "$@"
}

# Reset one setting. A missing key or a missing session is not an error here.
greset() {
  local schema="$1" key="$2"
  as_user gsettings reset "${schema}" "${key}" >/dev/null 2>&1 || true
}

greset_all() {
  local schema="$1"
  as_user gsettings reset-recursively "${schema}" >/dev/null 2>&1 || true
}

remove_path() {
  local path="$1"
  if [[ -e "${path}" || -L "${path}" ]]; then
    rm -rf -- "${path}"
    say "Removed ${path}"
  fi
}

# Rebuild the boot menu after a change to /etc/default/grub.
rebuild_boot_menu() {
  if ! command -v update-grub >/dev/null 2>&1; then
    warn "update-grub not found. Run it later with: sudo update-grub"
    return 1
  fi
  if ! update-grub >/dev/null 2>&1; then
    warn "The boot menu was not rebuilt. Run it later with: sudo update-grub"
    return 1
  fi
}

step "Checking the system"
say "Northstar OS ${NORTHSTAR_VERSION} uninstall, built ${KIT_DATE}."
say "User: ${TARGET_USER} (${TARGET_HOME})"

if [[ "${HAVE_SESSION}" != "yes" ]]; then
  warn "No desktop session found for ${TARGET_USER}. The desktop settings and extensions are not reset. Log in to the desktop and run this script again to finish that part."
fi

# ---------------------------------------------------------------------------
# Old name
# ---------------------------------------------------------------------------
step "Removing files of the old FujiOS name, if present"
if [[ -f /usr/share/plymouth/themes/fujios/fujios.plymouth ]]; then
  update-alternatives --remove default.plymouth \
    /usr/share/plymouth/themes/fujios/fujios.plymouth >/dev/null 2>&1 || true
fi
for old in \
  /usr/share/gdm/dconf/92-fujios-wallpaper \
  /usr/share/pixmaps/fujios-logo.png \
  /usr/share/backgrounds/fujios \
  /usr/share/plymouth/themes/fujios \
  /var/cache/fujios; do
  remove_path "${old}"
done

# ---------------------------------------------------------------------------
# 1. Desktop settings
# ---------------------------------------------------------------------------
step "Putting the desktop settings back"
greset org.gnome.desktop.interface gtk-theme
greset org.gnome.desktop.interface icon-theme
greset org.gnome.desktop.interface cursor-theme
greset org.gnome.desktop.interface cursor-size
greset org.gnome.desktop.interface font-name
greset org.gnome.desktop.interface document-font-name
greset org.gnome.desktop.interface color-scheme
greset org.gnome.desktop.interface clock-show-weekday
greset org.gnome.desktop.wm.preferences button-layout
greset org.gnome.desktop.wm.preferences titlebar-font
greset org.gnome.desktop.background picture-uri
greset org.gnome.desktop.background picture-uri-dark
greset org.gnome.desktop.background picture-options
greset org.gnome.desktop.screensaver picture-uri
greset org.gnome.desktop.screensaver picture-options
greset_all "${DOCK}"
greset org.gnome.shell.extensions.user-theme name
say "Theme, font, window buttons, wallpapers and dock set back to the Ubuntu values."

step "Turning off the extensions Northstar OS added"
for uuid in "${EXT_APPS_MENU}" "${EXT_USER_THEME}"; do
  if as_user gnome-extensions disable "${uuid}" >/dev/null 2>&1; then
    say "Disabled ${uuid}"
  fi
done

# ---------------------------------------------------------------------------
# 2. Theme files in the home folder
# ---------------------------------------------------------------------------
step "Removing the theme, icon and cursor files"
shopt -s nullglob
for dir in "${THEMES_DIR}"/WhiteSur* "${ICONS_DIR}"/WhiteSur*; do
  remove_path "${dir}"
done
shopt -u nullglob

for file in "${GTK4_DIR}/gtk.css" "${GTK4_DIR}/gtk-dark.css"; do
  remove_path "${file}"
done

# Firefox: the theme folder and the chrome link in each profile.
for root in \
  "${TARGET_HOME}/snap/firefox/common/.mozilla/firefox" \
  "${TARGET_HOME}/.mozilla/firefox" \
  "${TARGET_HOME}/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
  [[ -d "${root}" ]] || continue
  remove_path "${root}/firefox-themes"
  shopt -s nullglob
  for prof in "${root}"/*default*; do
    if [[ -L "${prof}/chrome" ]]; then
      rm -f -- "${prof}/chrome"
      say "Removed the Firefox theme link in $(basename "${prof}")"
    fi
  done
  shopt -u nullglob
done

# ---------------------------------------------------------------------------
# 3. Login screen
# ---------------------------------------------------------------------------
step "Restoring the login screen"
if [[ -f "${LOGIN_FILE}" ]]; then
  rm -f -- "${LOGIN_FILE}"
  say "Removed ${LOGIN_FILE}"
fi
remove_path "${LOGIN_LOGO}"

# Take the Northstar OS block out of the greeter defaults, if it is there.
GREETER_DEFAULTS="/etc/gdm3/greeter.dconf-defaults"
if [[ -f "${GREETER_DEFAULTS}" ]] && grep -q '^# Northstar OS start$' "${GREETER_DEFAULTS}"; then
  sed -i '/^# Northstar OS start$/,/^# Northstar OS end$/d' "${GREETER_DEFAULTS}"
  say "Removed the Northstar OS block from ${GREETER_DEFAULTS}"
fi

if [[ -x /usr/share/gdm/generate-config ]]; then
  if /usr/share/gdm/generate-config >/dev/null 2>&1; then
    say "Login screen settings rebuilt."
  else
    warn "Could not rebuild the login screen settings. Run: sudo /usr/share/gdm/generate-config"
  fi
fi

# Reset every login screen key the setup may have written.
if command -v machinectl >/dev/null 2>&1; then
  machinectl shell gdm@ /bin/bash -c \
    "gsettings reset com.ubuntu.login-screen background-picture-uri; gsettings reset com.ubuntu.login-screen background-size; gsettings reset org.gnome.desktop.background picture-uri; gsettings reset org.gnome.desktop.background picture-uri-dark; gsettings reset org.gnome.desktop.background picture-options; gsettings reset org.gnome.login-screen logo" >/dev/null 2>&1 || true
fi
if command -v machinectl >/dev/null 2>&1 \
  && as_user gsettings list-schemas 2>/dev/null | grep -qx 'com.ubuntu.login-screen'; then
  machinectl shell gdm@ /bin/bash -c \
    "gsettings reset com.ubuntu.login-screen background-picture-uri" >/dev/null 2>&1 || true
fi

# ---------------------------------------------------------------------------
# 4. Boot screen
# ---------------------------------------------------------------------------
# The optional setup step can rename the boot menu. Put the old name back.
if [[ -f "${GRUB_BACKUP}" ]] || grep -qs '^GRUB_DISTRIBUTOR="Northstar OS"$' "${GRUB_DEFAULTS}"; then
  step "Restoring the boot menu name"
  if [[ -f "${GRUB_BACKUP}" ]]; then
    cp -a "${GRUB_BACKUP}" "${GRUB_DEFAULTS}"
    rm -f "${GRUB_BACKUP}"
    say "Old boot menu file put back."
  else
    sed -i 's|^GRUB_DISTRIBUTOR=.*|GRUB_DISTRIBUTOR=`( . /etc/os-release \&\& echo ${NAME} )`|' "${GRUB_DEFAULTS}"
    say "Boot menu name set back to the Ubuntu name."
  fi
  rebuild_boot_menu || true
fi

step "Restoring the boot screen"
BOOT_CHANGED="false"
if [[ -f "${PLY_DEST}/northstar.plymouth" ]]; then
  if update-alternatives --remove default.plymouth "${PLY_DEST}/northstar.plymouth" >/dev/null 2>&1; then
    BOOT_CHANGED="true"
    say "Northstar OS boot theme unregistered."
  else
    warn "Could not unregister the Northstar OS boot theme. Run: sudo update-alternatives --remove default.plymouth ${PLY_DEST}/northstar.plymouth"
  fi
fi
remove_path "${PLY_DEST}"

if [[ "${BOOT_CHANGED}" == "true" ]]; then
  say "Rebuilding the boot file. This can take a minute."
  if update-initramfs -u -k all >/dev/null 2>&1; then
    say "Boot file rebuilt. Ubuntu shows its own boot screen again."
  else
    warn "The boot file was not rebuilt. Run: sudo update-initramfs -u -k all"
  fi
fi

# ---------------------------------------------------------------------------
# 5. Wallpapers and downloads
# ---------------------------------------------------------------------------
step "Removing the Northstar OS wallpapers and the download cache"
remove_path "${WALL_DEST}"
remove_path "${CACHE_DIR}"

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
printf '\n'
if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  printf 'Notes:\n'
  for w in "${WARNINGS[@]}"; do printf '  - %s\n' "${w}"; done
  printf '\n'
fi
printf 'The extra packages the setup added can stay. They do no harm.\n'
printf 'The kit folder is still on disk. Delete it with: rm -rf ~/northstar-kit\n'
printf 'Northstar OS %s removed: log out and back in, then restart the laptop\n' "${NORTHSTAR_VERSION}"
