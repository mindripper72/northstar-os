#!/usr/bin/env bash
#
# Northstar OS 1.4 setup script.
# Turns a fresh Ubuntu 24.04 or 26.04 LTS desktop install into Northstar OS.
#
# Run from the kit folder:
#     sudo ./northstar-setup.sh
#
# The boot menu entries are renamed to Northstar OS. To keep the Ubuntu name:
#     sudo NORTHSTAR_BOOT_NAME=0 ./northstar-setup.sh
#
# The script is safe to run again. Every step overwrites the same files and
# sets the same values, so a second run changes nothing harmful.
#
set -Eeuo pipefail
IFS=$'\n\t'

readonly NORTHSTAR_VERSION="1.4"
readonly KIT_DATE="2026-12-10"
readonly KIT_RELEASES="24.04 and 26.04"

# Boot menu rename. On by default; NORTHSTAR_BOOT_NAME=0 keeps the Ubuntu name.
boot_flag="${NORTHSTAR_BOOT_NAME:-1}"
boot_flag="${boot_flag,,}"
case "${boot_flag}" in
  0|""|no|false|off) BOOT_RENAME="false" ;;
  *) BOOT_RENAME="true" ;;
esac
readonly BOOT_RENAME

# ---------------------------------------------------------------------------
# Pinned upstream sources. All four URLs answered HTTP 200 on 2026-12-10.
# WhiteSur is MIT/GPL free software by Vinceliuice.
# ---------------------------------------------------------------------------
readonly GTK_TAG="2026-09-10"
readonly ICON_TAG="2026-09-10"
readonly CURSOR_SHA="e190baf618ed95ee217d2fd45589bd309b37672b"
readonly FIREFOX_SHA="ecc6465e2d30278a0f76604e622e3df8ac08ae1c"

readonly GTK_URL="https://github.com/vinceliuice/WhiteSur-gtk-theme/archive/refs/tags/${GTK_TAG}.tar.gz"
readonly ICON_URL="https://github.com/vinceliuice/WhiteSur-icon-theme/archive/refs/tags/${ICON_TAG}.tar.gz"
readonly CURSOR_URL="https://github.com/vinceliuice/WhiteSur-cursors/archive/${CURSOR_SHA}.tar.gz"
readonly FIREFOX_URL="https://github.com/vinceliuice/WhiteSur-firefox-theme/archive/${FIREFOX_SHA}.tar.gz"

# Packages that must exist in the Ubuntu archive.
# Checked against the noble (24.04) and resolute (26.04) indexes on 2026-12-10.
readonly -a PKGS_COMMON=(
  sassc
  fonts-inter
  dconf-cli
  libglib2.0-bin
  gtk-update-icon-cache
  libxml2-utils
  gnome-shell-extensions
  systemd-container
  plymouth
  curl
  xz-utils
  ca-certificates
)

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
readonly WALL_SRC="${SCRIPT_DIR}/wallpapers"
readonly BRAND_SRC="${SCRIPT_DIR}/branding"
readonly WALL_DEST="/usr/share/backgrounds/northstar"
readonly CACHE_DIR="/var/cache/northstar"
readonly GRUB_DEFAULTS="/etc/default/grub"
readonly GRUB_BACKUP="/etc/default/grub.northstar-backup"
WORK_DIR="$(mktemp -d /tmp/northstar.XXXXXX)"
readonly WORK_DIR

# Names installed by the WhiteSur installers.
readonly GTK_THEME_DARK="WhiteSur-Dark"
readonly GTK_THEME_LIGHT="WhiteSur-Light"
readonly ICON_THEME_DARK="WhiteSur-dark"
readonly ICON_THEME_LIGHT="WhiteSur-light"
readonly CURSOR_THEME="WhiteSur-cursors"

WARNINGS=()

trap 'rm -rf "${WORK_DIR}"' EXIT

say()  { printf '  %s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
warn() { WARNINGS+=("$*"); printf '  WARNING: %s\n' "$*" >&2; }
fail() {
  printf '\nNORTHSTAR ERROR: %s\n' "$*" >&2
  printf 'Northstar OS stopped. Nothing else was changed.\n' >&2
  exit 1
}

# Rebuild the boot menu after a change to /etc/default/grub.
rebuild_boot_menu() {
  if ! command -v update-grub >/dev/null 2>&1; then
    warn "update-grub not found. The boot menu was not rebuilt."
    return 1
  fi
  if ! update-grub >/dev/null 2>&1; then
    warn "The boot menu was not rebuilt. Finish it later with: sudo update-grub"
    return 1
  fi
}

# ---------------------------------------------------------------------------
# Checks
# ---------------------------------------------------------------------------
[[ ${EUID} -eq 0 ]] || fail "Run this script with sudo: sudo ./northstar-setup.sh"

TARGET_USER="${SUDO_USER:-}"
if [[ -z "${TARGET_USER}" || "${TARGET_USER}" == "root" ]]; then
  fail "Run this script with sudo from your own desktop account, like this: sudo ./northstar-setup.sh (do not use su)."
fi
id -u "${TARGET_USER}" >/dev/null 2>&1 || fail "User ${TARGET_USER} does not exist."

TARGET_UID="$(id -u "${TARGET_USER}")"
readonly TARGET_UID
TARGET_HOME="$(getent passwd "${TARGET_USER}" | cut -d: -f6)"
readonly TARGET_HOME
[[ -d "${TARGET_HOME}" ]] || fail "Home folder of ${TARGET_USER} not found."

readonly RUNTIME_DIR="/run/user/${TARGET_UID}"
[[ -S "${RUNTIME_DIR}/bus" ]] || fail "No desktop session for ${TARGET_USER} at ${RUNTIME_DIR}/bus. Log in to the Ubuntu desktop, open a terminal, and run this script again."

# shellcheck source=/dev/null
. /etc/os-release

step "Checking the system"
say "Northstar OS ${NORTHSTAR_VERSION} kit, built ${KIT_DATE}. Supports Ubuntu ${KIT_RELEASES} LTS."
say "This system: ${PRETTY_NAME:-unknown} (VERSION_ID ${VERSION_ID:-unknown})."

if [[ "${ID:-}" != "ubuntu" ]]; then
  fail "This kit needs Ubuntu 24.04 LTS or 26.04 LTS desktop. This system is ${PRETTY_NAME:-unknown} (VERSION_ID ${VERSION_ID:-unknown})."
fi
case "${VERSION_ID:-}" in
  24.04) UBUNTU_SERIES="noble" ;;
  26.04) UBUNTU_SERIES="resolute" ;;
  *)     fail "This kit needs Ubuntu 24.04 LTS or 26.04 LTS desktop. This system is ${PRETTY_NAME:-unknown} (VERSION_ID ${VERSION_ID:-unknown}). If this system is 24.04 or 26.04, the copy of the script is old: download the kit again and unzip it over the old folder." ;;
esac
readonly UBUNTU_SERIES
say "Release ${UBUNTU_SERIES} detected, this kit supports it."

# Ubuntu 26.04 moved the dock and the tray icons into one package. The two old
# names are only virtual packages there, so ask for the new name instead.
if [[ "${UBUNTU_SERIES}" == "resolute" ]]; then
  readonly -a PKGS=("${PKGS_COMMON[@]}" gnome-shell-ubuntu-extensions)
else
  readonly -a PKGS=("${PKGS_COMMON[@]}" gnome-shell-extension-appindicator gnome-shell-extension-ubuntu-dock)
fi

command -v gsettings >/dev/null 2>&1 || fail "gsettings not found. Install the Ubuntu desktop (ubuntu-desktop) first."
command -v gnome-shell >/dev/null 2>&1 || fail "GNOME Shell not found. Northstar OS needs the Ubuntu GNOME desktop."

if [[ ! -d "${WALL_SRC}" ]]; then
  fail "Wallpaper folder not found: ${WALL_SRC}. Keep the wallpapers folder next to northstar-setup.sh."
fi
for f in northstar-default.jpg northstar-dark.jpg northstar-light.jpg; do
  [[ -s "${WALL_SRC}/${f}" ]] || fail "Missing wallpaper: ${WALL_SRC}/${f}. Copy the whole kit folder, not only the script."
done
if [[ ! -s "${WALL_SRC}/northstar-night.jpg" ]]; then
  warn "northstar-night.jpg is missing. The night wallpaper will not be installed."
fi

for f in northstar-wordmark.png northstar-logo.png northstar-mark.png northstar.plymouth northstar.script northstar-activities-white.svg northstar-activities-black.svg; do
  [[ -s "${BRAND_SRC}/${f}" ]] \
    || fail "Missing branding file: ${BRAND_SRC}/${f}. Copy the whole kit folder, not only the script."
done
for n in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16; do
  [[ -s "${BRAND_SRC}/ring-${n}.png" ]] \
    || fail "Missing boot screen picture: ${BRAND_SRC}/ring-${n}.png. Copy the whole kit folder, not only the script."
done

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
as_user() {
  runuser -u "${TARGET_USER}" -- env \
    HOME="${TARGET_HOME}" \
    USER="${TARGET_USER}" \
    LOGNAME="${TARGET_USER}" \
    TERM="${TERM:-xterm-256color}" \
    XDG_RUNTIME_DIR="${RUNTIME_DIR}" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=${RUNTIME_DIR}/bus" \
    "$@"
}

fetch() {
  local url="$1" dest="$2"
  if [[ -s "${dest}" ]]; then
    say "Cached: $(basename "${dest}")"
    return 0
  fi
  say "Downloading ${url}"
  curl --fail --location --retry 2 --connect-timeout 20 --max-time 600 \
    --output "${dest}.part" "${url}" \
    || fail "Download failed: ${url}
Check the network, then run the script again."
  [[ -s "${dest}.part" ]] || fail "Download was empty: ${url}"
  mv -f "${dest}.part" "${dest}"
}

untar() {
  local file="$1" dir="$2"
  mkdir -p "${dir}"
  tar -xzf "${file}" -C "${dir}" || fail "Cannot unpack ${file}. Delete ${CACHE_DIR} and run the script again."
}

as_user_installer() {
  local dir="$1"
  shift
  as_user bash -c 'cd "$1" || exit 1; shift; ./install.sh "$@"' bash "${dir}" "$@" \
    || fail "Theme installer failed in ${dir}. Read the output above."
}

# Put the Northstar star on the Activities button in both shell themes.
# Returns 0 only when both themes really hold the star.
install_star() {
  local pair shell_theme colour shell_assets star_svg shell_css asset_name ok="true"
  for pair in "${GTK_THEME_DARK}:white" "${GTK_THEME_LIGHT}:black"; do
    shell_theme="${pair%%:*}"
    colour="${pair##*:}"
    shell_assets="${TARGET_HOME}/.themes/${shell_theme}/gnome-shell/assets"
    star_svg="${BRAND_SRC}/northstar-activities-${colour}.svg"
    if [[ ! -d "${shell_assets}" ]]; then
      warn "Top bar icon folder not found for ${shell_theme}. The panel keeps its default icon."
      ok="false"
      continue
    fi
    if ! install -m 0644 "${star_svg}" "${shell_assets}/activities.svg" \
      || ! install -m 0644 "${star_svg}" "${shell_assets}/activities-white.svg"; then
      warn "The top bar picture in ${shell_theme} could not be written."
      ok="false"
      continue
    fi
    chown "${TARGET_USER}" "${shell_assets}/activities.svg" \
      "${shell_assets}/activities-white.svg"

    shell_css="${TARGET_HOME}/.themes/${shell_theme}/gnome-shell/gnome-shell.css"
    if [[ ! -f "${shell_css}" ]]; then
      warn "Theme stylesheet not found for ${shell_theme}. The top bar may keep its old picture."
      ok="false"
      continue
    fi

    # Copy the star over every picture name the theme asks for, in case the
    # theme names its panel picture differently in this GNOME version.
    while IFS= read -r asset_name; do
      [[ -n "${asset_name}" ]] || continue
      if ! install -m 0644 "${star_svg}" "${shell_assets}/${asset_name}"; then
        ok="false"
        break
      fi
      chown "${TARGET_USER}" "${shell_assets}/${asset_name}"
    done < <(grep -o 'assets/activities[^"]*\.svg' "${shell_css}" | sed 's|assets/||' | sort -u)

    # A rule at the end of the theme wins over the theme's own picture.
    install -m 0644 "${star_svg}" "${shell_assets}/northstar-activities.svg" || ok="false"
    chown "${TARGET_USER}" "${shell_assets}/northstar-activities.svg" 2>/dev/null || true
    if ! grep -q 'Northstar OS panel icon' "${shell_css}"; then
      if {
        printf '\n/* Northstar OS panel icon */\n'
        printf '#panelActivities { background-image: url("assets/northstar-activities.svg") !important; }\n'
      } >> "${shell_css}"; then
        say "Added the Northstar star rule to ${shell_css}"
      else
        warn "The star rule could not be added to ${shell_css}."
        ok="false"
      fi
    fi
    chown "${TARGET_USER}" "${shell_css}" 2>/dev/null || true

    cmp -s "${star_svg}" "${shell_assets}/activities.svg" || ok="false"
  done
  [[ "${ok}" == "true" ]]
}

gset() {
  local schema="$1" key="$2" value="$3"
  as_user gsettings set "${schema}" "${key}" "${value}" \
    || fail "Could not set ${schema} ${key}. Make sure ${TARGET_USER} is logged in to the GNOME desktop."
}

# ---------------------------------------------------------------------------
# Old name
# ---------------------------------------------------------------------------
# An older copy of this kit was called FujiOS. Take its files out first, so the
# two names do not fight over the login and boot screens.
LEGACY_FOUND="false"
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
  if [[ -e "${old}" ]]; then
    rm -rf -- "${old}"
    LEGACY_FOUND="true"
  fi
done
if [[ "${LEGACY_FOUND}" == "true" ]]; then
  say "Removed the files of the old FujiOS name."
fi

# ---------------------------------------------------------------------------
# 1. Packages
# ---------------------------------------------------------------------------
step "Installing packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq || fail "apt-get update failed. Check the network and the Ubuntu software sources."

for pkg in "${PKGS[@]}"; do
  apt-cache show "${pkg}" >/dev/null 2>&1 \
    || fail "Package '${pkg}' is not in the Ubuntu software sources for this release. Enable the main and universe repositories, run sudo apt update, and try again."
done
say "All ${#PKGS[@]} packages are available."

apt-get install -y --no-install-recommends "${PKGS[@]}" \
  || fail "Installing packages failed. Read the apt output above, fix the error, and run the script again."

for tool in sassc curl tar gsettings dconf gnome-extensions; do
  command -v "${tool}" >/dev/null 2>&1 || fail "Tool '${tool}' is missing after the package install."
done

# ---------------------------------------------------------------------------
# 2. Downloads
# ---------------------------------------------------------------------------
step "Downloading themes"
install -d -m 0755 "${CACHE_DIR}"

fetch "${GTK_URL}"     "${CACHE_DIR}/whitesur-gtk-${GTK_TAG}.tar.gz"
fetch "${ICON_URL}"    "${CACHE_DIR}/whitesur-icons-${ICON_TAG}.tar.gz"
fetch "${CURSOR_URL}"  "${CACHE_DIR}/whitesur-cursors-${CURSOR_SHA}.tar.gz"
fetch "${FIREFOX_URL}" "${CACHE_DIR}/whitesur-firefox-${FIREFOX_SHA}.tar.gz"

for pair in \
  "${CACHE_DIR}/whitesur-gtk-${GTK_TAG}.tar.gz:gtk" \
  "${CACHE_DIR}/whitesur-icons-${ICON_TAG}.tar.gz:icons" \
  "${CACHE_DIR}/whitesur-cursors-${CURSOR_SHA}.tar.gz:cursors" \
  "${CACHE_DIR}/whitesur-firefox-${FIREFOX_SHA}.tar.gz:firefox"; do
  untar "${pair%%:*}" "${WORK_DIR}/${pair##*:}"
done

GTK_DIR="$(find "${WORK_DIR}/gtk" -maxdepth 1 -mindepth 1 -type d -name 'WhiteSur-gtk-theme-*' | head -n 1)"
ICON_DIR="$(find "${WORK_DIR}/icons" -maxdepth 1 -mindepth 1 -type d -name 'WhiteSur-icon-theme-*' | head -n 1)"
CURSOR_DIR="$(find "${WORK_DIR}/cursors" -maxdepth 1 -mindepth 1 -type d -name 'WhiteSur-cursors-*' | head -n 1)"
FIREFOX_DIR="$(find "${WORK_DIR}/firefox" -maxdepth 1 -mindepth 1 -type d -name 'WhiteSur-firefox-theme-*' | head -n 1)"
[[ -n "${GTK_DIR}"    && -f "${GTK_DIR}/install.sh"    ]] || fail "GTK theme archive has no install.sh. Delete ${CACHE_DIR} and run again."
[[ -n "${ICON_DIR}"   && -f "${ICON_DIR}/install.sh"   ]] || fail "Icon theme archive has no install.sh. Delete ${CACHE_DIR} and run again."
[[ -n "${CURSOR_DIR}" && -f "${CURSOR_DIR}/install.sh" ]] || fail "Cursor theme archive has no install.sh. Delete ${CACHE_DIR} and run again."
[[ -n "${FIREFOX_DIR}" && -d "${FIREFOX_DIR}/src"      ]] || fail "Firefox theme archive has no src folder. Delete ${CACHE_DIR} and run again."

# The theme builders write temporary files inside their own source tree.
chown -R "${TARGET_USER}" "${WORK_DIR}"

# ---------------------------------------------------------------------------
# 3. Themes
# ---------------------------------------------------------------------------
step "Installing the GTK, icon and cursor themes"
say "This builds the theme with sassc and can take a few minutes."
as_user_installer "${GTK_DIR}" \
  -c light -c dark -o normal -a normal -t default -s standard --libadwaita \
  --shell -i simple -p 30

as_user_installer "${ICON_DIR}"
as_user_installer "${CURSOR_DIR}"

[[ -d "${TARGET_HOME}/.themes/${GTK_THEME_DARK}" ]]  || fail "GTK theme was not installed at ~/.themes/${GTK_THEME_DARK}."
[[ -d "${TARGET_HOME}/.themes/${GTK_THEME_LIGHT}" ]] || fail "GTK theme was not installed at ~/.themes/${GTK_THEME_LIGHT}."
[[ -d "${TARGET_HOME}/.local/share/icons/${ICON_THEME_DARK}" ]]  || fail "Icon theme was not installed at ~/.local/share/icons/${ICON_THEME_DARK}."
[[ -d "${TARGET_HOME}/.local/share/icons/${ICON_THEME_LIGHT}" ]] || fail "Icon theme was not installed at ~/.local/share/icons/${ICON_THEME_LIGHT}."
[[ -d "${TARGET_HOME}/.local/share/icons/${CURSOR_THEME}" ]]    || fail "Cursor theme was not installed at ~/.local/share/icons/${CURSOR_THEME}."

# The top bar button at the left is the Northstar star, not another company logo.
# If the theme keeps its old picture, remove both theme folders and build again.
if ! install_star; then
  say "The theme kept its old top bar picture. Building the theme again."
  rm -rf "${TARGET_HOME}/.themes/${GTK_THEME_DARK}" \
         "${TARGET_HOME}/.themes/${GTK_THEME_LIGHT}"
  as_user_installer "${GTK_DIR}" \
    -c light -c dark -o normal -a normal -t default -s standard --libadwaita \
    --shell -i simple -p 30
  install_star \
    || fail "The top bar picture is still not the Northstar star. Log out, then run the setup again."
fi
say "Themes installed for ${TARGET_USER}, with the Northstar star on the top bar."

# ---------------------------------------------------------------------------
# 4. Wallpapers
# ---------------------------------------------------------------------------
step "Installing wallpapers"
install -d -m 0755 "${WALL_DEST}"
install -m 0644 "${WALL_SRC}/northstar-default.jpg" "${WALL_DEST}/northstar-default.jpg"
install -m 0644 "${WALL_SRC}/northstar-dark.jpg"  "${WALL_DEST}/northstar-dark.jpg"
install -m 0644 "${WALL_SRC}/northstar-light.jpg" "${WALL_DEST}/northstar-light.jpg"
if [[ -s "${WALL_SRC}/northstar-night.jpg" ]]; then
  install -m 0644 "${WALL_SRC}/northstar-night.jpg" "${WALL_DEST}/northstar-night.jpg"
fi
say "Wallpapers copied to ${WALL_DEST}."

# ---------------------------------------------------------------------------
# 5. Look and feel
# ---------------------------------------------------------------------------
step "Applying the Northstar OS look"
gset org.gnome.desktop.interface gtk-theme        "${GTK_THEME_DARK}"
gset org.gnome.desktop.interface icon-theme       "${ICON_THEME_DARK}"
gset org.gnome.desktop.interface cursor-theme     "${CURSOR_THEME}"
gset org.gnome.desktop.interface cursor-size      24
gset org.gnome.desktop.interface font-name        "Inter 11"
gset org.gnome.desktop.interface document-font-name "Inter 11"
gset org.gnome.desktop.interface color-scheme     "prefer-dark"

# Window buttons on the left, like macOS.
gset org.gnome.desktop.wm.preferences button-layout "close,minimize,maximize:"
gset org.gnome.desktop.wm.preferences titlebar-font "Inter Bold 11"

# Desktop wallpaper: the Northstar default, with three more pictures to choose from.
gset org.gnome.desktop.background picture-uri      "file://${WALL_DEST}/northstar-default.jpg"
gset org.gnome.desktop.background picture-uri-dark "file://${WALL_DEST}/northstar-default.jpg"
gset org.gnome.desktop.background picture-options  "zoom"
gset org.gnome.desktop.screensaver picture-uri     "file://${WALL_DEST}/northstar-default.jpg"
gset org.gnome.desktop.screensaver picture-options "zoom"
say "Theme, font, window buttons and wallpapers set."

# ---------------------------------------------------------------------------
# 6. Top bar, dock and extensions
# ---------------------------------------------------------------------------
step "Building the top bar and the bottom dock"

enable_extension() {
  local uuid="$1"
  if [[ -d "/usr/share/gnome-shell/extensions/${uuid}" || -d "${TARGET_HOME}/.local/share/gnome-shell/extensions/${uuid}" ]]; then
    if as_user gnome-extensions enable "${uuid}" >/dev/null 2>&1; then
      say "Enabled ${uuid}"
    else
      warn "Could not enable ${uuid} now. Log out and back in, then run the script again."
    fi
  fi
}

# Application menu at the left of the top bar.
enable_extension "apps-menu@gnome-shell-extensions.gcampax.github.com"
# Shell theme support, needed for the WhiteSur top bar.
enable_extension "user-theme@gnome-shell-extensions.gcampax.github.com"
# Ubuntu dock, moved to the bottom below.
enable_extension "ubuntu-dock@ubuntu.com"
# System tray icons.
enable_extension "ubuntu-appindicators@ubuntu.com"
enable_extension "appindicatorsupport@rgcjonas.gmail.com"

# Bottom dock with a fixed icon size (no magnification), always visible.
DOCK="org.gnome.shell.extensions.dash-to-dock"
gset "${DOCK}" dock-position            "BOTTOM"
gset "${DOCK}" autohide                 "false"
gset "${DOCK}" dock-fixed               "true"
gset "${DOCK}" extend-height            "false"
gset "${DOCK}" icon-size-fixed          "true"
gset "${DOCK}" dash-max-icon-size       48
gset "${DOCK}" running-indicator-style  "DOTS"
gset "${DOCK}" click-action             "minimize"
gset "${DOCK}" show-trash               "true"
gset "${DOCK}" show-mounts              "false"
gset "${DOCK}" transparency-mode        "FIXED"
gset "${DOCK}" background-opacity       0.85

# WhiteSur shell theme for the top bar.
if [[ -d "/usr/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com" ]]; then
  gset org.gnome.shell.extensions.user-theme name "${GTK_THEME_DARK}"
fi

gset org.gnome.desktop.interface clock-show-weekday "true"
say "Top bar, dock and tray configured."

# ---------------------------------------------------------------------------
# 7. Login screen wallpaper and Northstar OS name
# ---------------------------------------------------------------------------
step "Setting the login screen wallpaper and name"
LOGIN_URI="file://${WALL_DEST}/northstar-dark.jpg"
LOGIN_LOGO="/usr/share/pixmaps/northstar-logo.png"
readonly LOGIN_LOGO
install -m 0644 "${BRAND_SRC}/northstar-logo.png" "${LOGIN_LOGO}"
LOGIN_DONE="false"

# The login screen reads its own settings database. Both 24.04 and 26.04 build
# that database from the files in /usr/share/gdm/dconf.
if [[ -d /usr/share/gdm/dconf && -x /usr/share/gdm/generate-config ]]; then
  cat > /usr/share/gdm/dconf/92-northstar-wallpaper <<EOF
[com/ubuntu/login-screen]
background-picture-uri='${LOGIN_URI}'
background-size='cover'
background-color='#000000'

[org/gnome/desktop/background]
picture-uri='${LOGIN_URI}'
picture-uri-dark='${LOGIN_URI}'
picture-options='zoom'

[org/gnome/login-screen]
logo='${LOGIN_LOGO}'
EOF
  chmod 0644 /usr/share/gdm/dconf/92-northstar-wallpaper
  if /usr/share/gdm/generate-config >/dev/null 2>&1; then
    LOGIN_DONE="true"
  fi
fi

# Ubuntu also reads /etc/gdm3/greeter.dconf-defaults at start. Add the picture
# there, so both login settings files say the same thing.
GREETER_DEFAULTS="/etc/gdm3/greeter.dconf-defaults"
if [[ -d /etc/gdm3 ]]; then
  if [[ -f "${GREETER_DEFAULTS}" ]]; then
    sed -i '/^# Northstar OS start$/,/^# Northstar OS end$/d' "${GREETER_DEFAULTS}" 2>/dev/null || true
  fi
  {
    printf '# Northstar OS start\n'
    printf '[com/ubuntu/login-screen]\n'
    printf "background-picture-uri='%s'\n" "${LOGIN_URI}"
    printf "background-size='cover'\n"
    printf '# Northstar OS end\n'
  } >> "${GREETER_DEFAULTS}"
  say "Login screen picture written to ${GREETER_DEFAULTS}."
fi

# Write the picture into the login user's own settings too. On Ubuntu 26.04 this
# is the setting the login screen reads. This needs the systemd-container package.
if command -v machinectl >/dev/null 2>&1; then
  GDM_SET="gsettings set com.ubuntu.login-screen background-picture-uri '${LOGIN_URI}'; gsettings set com.ubuntu.login-screen background-size 'cover'; gsettings set org.gnome.desktop.background picture-uri '${LOGIN_URI}'; gsettings set org.gnome.desktop.background picture-uri-dark '${LOGIN_URI}'; gsettings set org.gnome.desktop.background picture-options 'zoom'; gsettings set org.gnome.login-screen logo '${LOGIN_LOGO}'"
  if machinectl shell gdm@ /bin/bash -c "${GDM_SET}" >/dev/null 2>&1; then
    LOGIN_DONE="true"
    say "Login screen picture written to the login user's settings."
  fi
fi

# Ubuntu 24.04 has one more login screen key of its own. Set it too.
if command -v machinectl >/dev/null 2>&1 \
  && as_user gsettings list-schemas 2>/dev/null | grep -qx 'com.ubuntu.login-screen'; then
  if machinectl shell gdm@ /bin/bash -c \
      "gsettings set com.ubuntu.login-screen background-picture-uri '${LOGIN_URI}'" >/dev/null 2>&1; then
    LOGIN_DONE="true"
  fi
fi

if [[ "${LOGIN_DONE}" == "true" ]]; then
  say "Login screen wallpaper and Northstar OS name set."
else
  warn "Could not set the login screen wallpaper. Everything else is applied. Restart the laptop. If the old wallpaper is still there, the login screen keeps its own picture on this system."
fi

# ---------------------------------------------------------------------------
# 7b. Boot screen
# ---------------------------------------------------------------------------
step "Installing the Northstar OS boot screen"
readonly PLY_DEST="/usr/share/plymouth/themes/northstar"
readonly PLY_SELECT="/usr/share/plymouth/themes/default.plymouth"
BOOT_DONE="false"

if [[ -d /usr/share/plymouth/themes && -d /usr/lib/x86_64-linux-gnu/plymouth ]]; then
  install -d -m 0755 "${PLY_DEST}"
  install -m 0644 "${BRAND_SRC}/northstar.plymouth" "${PLY_DEST}/northstar.plymouth"
  install -m 0644 "${BRAND_SRC}/northstar.script"   "${PLY_DEST}/northstar.script"
  install -m 0644 "${BRAND_SRC}/northstar-mark.png" "${PLY_DEST}/northstar-mark.png"
  cp -f "${BRAND_SRC}"/ring-*.png "${PLY_DEST}/" \
    || fail "Could not copy the boot screen pictures to ${PLY_DEST}."
  chmod 0644 "${PLY_DEST}"/*.png

  if update-alternatives --install "${PLY_SELECT}" default.plymouth \
        "${PLY_DEST}/northstar.plymouth" 1000 >/dev/null 2>&1 \
    && update-alternatives --set default.plymouth "${PLY_DEST}/northstar.plymouth" >/dev/null 2>&1; then
    BOOT_DONE="true"
    say "Northstar OS boot theme selected."
  else
    warn "Could not select the Northstar OS boot screen. The old boot screen stays."
  fi

  if [[ "${BOOT_DONE}" == "true" ]]; then
    say "Rebuilding the boot file. This can take a minute."
    if update-initramfs -u -k all >/dev/null 2>&1; then
      say "Boot screen ready. It appears at the next start."
    else
      warn "The boot file was not rebuilt. Finish it later with: sudo update-initramfs -u -k all"
    fi
  fi
else
  warn "Plymouth is not installed. The boot screen was not changed."
fi

# ---------------------------------------------------------------------------
# 7b. Boot menu name (optional)
# ---------------------------------------------------------------------------
if [[ "${BOOT_RENAME}" == "true" ]]; then
  step "Renaming the boot menu"
  if [[ ! -f "${GRUB_DEFAULTS}" ]]; then
    warn "No ${GRUB_DEFAULTS} on this system. The boot menu name was not changed."
  else
    if [[ ! -f "${GRUB_BACKUP}" ]]; then
      cp -a "${GRUB_DEFAULTS}" "${GRUB_BACKUP}"
      say "Saved the old boot menu file to ${GRUB_BACKUP}"
    fi
    if grep -q '^GRUB_DISTRIBUTOR=' "${GRUB_DEFAULTS}"; then
      sed -i 's|^GRUB_DISTRIBUTOR=.*|GRUB_DISTRIBUTOR="Northstar OS"|' "${GRUB_DEFAULTS}"
    else
      printf 'GRUB_DISTRIBUTOR="Northstar OS"\n' >> "${GRUB_DEFAULTS}"
    fi
    if rebuild_boot_menu; then
      say "Boot menu entries now say Northstar OS."
    fi
  fi
fi

# ---------------------------------------------------------------------------
# 8. Firefox
# ---------------------------------------------------------------------------
step "Matching Firefox"
FF_ROOT=""
for candidate in \
  "${TARGET_HOME}/snap/firefox/common/.mozilla/firefox" \
  "${TARGET_HOME}/.mozilla/firefox" \
  "${TARGET_HOME}/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
  if [[ -d "${candidate}" ]]; then
    FF_ROOT="${candidate}"
    break
  fi
done

if [[ -z "${FF_ROOT}" ]]; then
  warn "Firefox profile not found. Start Firefox once, close it, and run this script again to theme Firefox."
else
  FF_THEME_DIR="${FF_ROOT}/firefox-themes"
  rm -rf "${FF_THEME_DIR}"
  install -d -m 0755 "${FF_THEME_DIR}"
  cp -R "${FIREFOX_DIR}/src/WhiteSur" "${FF_THEME_DIR}/"
  cp -R "${FIREFOX_DIR}/src/common/icons"       "${FF_THEME_DIR}/WhiteSur/"
  cp -R "${FIREFOX_DIR}/src/common/titlebuttons" "${FF_THEME_DIR}/WhiteSur/"
  cp -R "${FIREFOX_DIR}/src/common/pages"       "${FF_THEME_DIR}/WhiteSur/"
  cp -f "${FIREFOX_DIR}/src/common/"*.css       "${FF_THEME_DIR}/WhiteSur/"
  install -d -m 0755 "${FF_THEME_DIR}/WhiteSur/parts"
  cp -f "${FIREFOX_DIR}/src/common/parts/"*.css "${FF_THEME_DIR}/WhiteSur/parts/"
  cp -f "${FIREFOX_DIR}/src/customChrome.css"        "${FF_THEME_DIR}/customChrome.css"
  cp -f "${FIREFOX_DIR}/src/userChrome-WhiteSur.css" "${FF_THEME_DIR}/userChrome.css"
  cp -f "${FIREFOX_DIR}/src/userContent-WhiteSur.css" "${FF_THEME_DIR}/userContent.css"

  FF_PROFILES=0
  shopt -s nullglob
  for prof in "${FF_ROOT}"/*default*; do
    [[ -f "${prof}/prefs.js" ]] || continue
    FF_PROFILES=$((FF_PROFILES + 1))
    rm -rf "${prof}/chrome"
    ln -s "${FF_THEME_DIR}" "${prof}/chrome"
    touch "${prof}/user.js"
    add_pref() {
      grep -qxF "$1" "${prof}/user.js" || printf '%s\n' "$1" >>"${prof}/user.js"
    }
    add_pref 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
    add_pref 'user_pref("browser.tabs.drawInTitlebar", true);'
    add_pref 'user_pref("browser.uidensity", 0);'
    add_pref 'user_pref("mozilla.widget.use-argb-visuals", true);'
    add_pref 'user_pref("widget.gtk.rounded-bottom-corners.enabled", true);'
  done
  shopt -u nullglob

  chown -R "${TARGET_USER}" "${FF_THEME_DIR}"
  for prof in "${FF_ROOT}"/*default*; do
    if [[ -d "${prof}" ]]; then
      chown -h "${TARGET_USER}" "${prof}/chrome" 2>/dev/null || true
      [[ -f "${prof}/user.js" ]] && chown "${TARGET_USER}" "${prof}/user.js"
    fi
  done

  if [[ "${FF_PROFILES}" -eq 0 ]]; then
    warn "Firefox is installed but has no profile yet. Start Firefox once, close it, and run this script again."
  else
    say "Firefox theme applied to ${FF_PROFILES} profile(s)."
    if pgrep -u "${TARGET_UID}" -x firefox >/dev/null 2>&1; then
      warn "Firefox is running. Close Firefox completely, then start it again to see the new theme."
    fi
  fi
fi

# ---------------------------------------------------------------------------
# 9. Checks
# ---------------------------------------------------------------------------
step "Checking the result"
CHECKS_FAILED=0
readonly REPORT_FILE="${TARGET_HOME}/northstar-report.txt"

ok_line() {
  printf '  OK    %s\n' "$*"
}
bad_line() {
  printf '  FAIL  %s\n' "$*"
  WARNINGS+=("$*")
  CHECKS_FAILED=$((CHECKS_FAILED + 1))
}

# Top bar star, in both themes.
for pair in "${GTK_THEME_DARK}:white" "${GTK_THEME_LIGHT}:black"; do
  shell_theme="${pair%%:*}"
  colour="${pair##*:}"
  star_file="${TARGET_HOME}/.themes/${shell_theme}/gnome-shell/assets/activities.svg"
  if cmp -s "${BRAND_SRC}/northstar-activities-${colour}.svg" "${star_file}"; then
    ok_line "Top bar star is in ${shell_theme}"
  else
    bad_line "Top bar star is missing in ${shell_theme} at ${star_file}. Log out, then run this script again."
  fi
  theme_css="${TARGET_HOME}/.themes/${shell_theme}/gnome-shell/gnome-shell.css"
  if grep -qs 'Northstar OS panel icon' "${theme_css}"; then
    ok_line "Top bar star rule is in ${shell_theme}"
  else
    bad_line "Top bar star rule is missing in ${theme_css}"
  fi
done

# Default desktop wallpaper.
if [[ -s "${WALL_DEST}/northstar-default.jpg" ]]; then
  ok_line "Default wallpaper is on disk: ${WALL_DEST}/northstar-default.jpg"
else
  bad_line "Default wallpaper is missing at ${WALL_DEST}/northstar-default.jpg"
fi
DESKTOP_PICTURE="$(as_user gsettings get org.gnome.desktop.background picture-uri 2>/dev/null | tr -d "'\"" || true)"
if [[ "${DESKTOP_PICTURE}" == "file://${WALL_DEST}/northstar-default.jpg" ]]; then
  ok_line "Desktop uses the default wallpaper"
else
  bad_line "Desktop does not use the default wallpaper. It answers: '${DESKTOP_PICTURE:-no answer}'"
fi

# Login screen picture file and login name file.
if [[ -s "${WALL_DEST}/northstar-dark.jpg" ]]; then
  ok_line "Login screen picture is on disk: ${WALL_DEST}/northstar-dark.jpg"
else
  bad_line "Login screen picture is missing at ${WALL_DEST}/northstar-dark.jpg"
fi
if [[ -f /usr/share/gdm/dconf/92-northstar-wallpaper ]]; then
  ok_line "Login screen settings file is in place"
else
  bad_line "Login screen settings file is missing at /usr/share/gdm/dconf/92-northstar-wallpaper"
fi

# What the login user itself reads. This is the setting 26.04 uses.
GDM_PICTURE=""
if command -v machinectl >/dev/null 2>&1; then
  GDM_PICTURE="$(machinectl shell gdm@ /bin/bash -c \
    "gsettings get com.ubuntu.login-screen background-picture-uri" 2>/dev/null \
    | tr -d "'\"" | grep -v '^[[:space:]]*$' | tail -n 1 || true)"
fi
if [[ "${GDM_PICTURE}" == "${LOGIN_URI}" ]]; then
  ok_line "Login screen reads the picture: ${GDM_PICTURE}"
else
  bad_line "The login user does not read the picture yet. It answers: '${GDM_PICTURE:-no answer}'. Restart the laptop and run the script again. If this line still fails, keep this output."
fi
if grep -aqs "${LOGIN_URI}" /var/lib/gdm3/greeter-dconf-defaults \
  || grep -aqs "${LOGIN_URI}" /var/lib/gdm/greeter-dconf-defaults; then
  ok_line "Login settings database holds the picture"
else
  bad_line "Login settings database does not hold the picture. Run: sudo /usr/share/gdm/generate-config"
fi

# Boot screen theme and its pictures.
if [[ "$(readlink -f /usr/share/plymouth/themes/default.plymouth 2>/dev/null)" == "${PLY_DEST}/northstar.plymouth" ]]; then
  ok_line "Boot screen is the Northstar ring"
else
  bad_line "Boot screen is not selected. Run: sudo update-alternatives --config default.plymouth"
fi
if [[ -s "${PLY_DEST}/ring-16.png" && -s "${PLY_DEST}/northstar-mark.png" ]]; then
  ok_line "Boot screen pictures are in place"
else
  bad_line "Boot screen pictures are missing in ${PLY_DEST}"
fi

# Boot menu name, only when the optional step was on.
if [[ "${BOOT_RENAME}" == "true" ]]; then
  if grep -qs "menuentry 'Northstar OS" /boot/grub/grub.cfg 2>/dev/null; then
    ok_line "Boot menu shows the Northstar OS name"
  else
    bad_line "Boot menu still shows the old name. Run: sudo update-grub"
  fi
fi

if [[ "${CHECKS_FAILED}" -eq 0 ]]; then
  say "All checks passed."
else
  say "${CHECKS_FAILED} check(s) did not pass. Read the FAIL lines above."
fi

# A small text file with the facts, for when the top bar keeps its old picture.
{
  printf 'Northstar OS report\n'
  printf 'System: %s\n' "${PRETTY_NAME:-unknown}"
  printf 'Shell theme setting: '
  as_user gsettings get org.gnome.shell.extensions.user-theme name 2>/dev/null || printf 'unknown\n'
  printf 'Icon theme setting: '
  as_user gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null || printf 'unknown\n'
  printf '\nTheme folders:\n'
  ls -d "${TARGET_HOME}/.themes"/*/gnome-shell 2>/dev/null || printf 'none\n'
  printf '\nPanel pictures:\n'
  ls -l "${TARGET_HOME}/.themes"/*/gnome-shell/assets/activities*.svg \
    "${TARGET_HOME}/.themes"/*/gnome-shell/assets/northstar-activities.svg 2>/dev/null || printf 'none\n'
  printf '\nPicture names the theme asks for:\n'
  grep -o 'assets/activities[^"]*\.svg' "${TARGET_HOME}/.themes"/*/gnome-shell/gnome-shell.css 2>/dev/null \
    | sed 's|assets/||' | sort -u || printf 'none\n'
  printf '\nBoot menu name line in /etc/default/grub:\n'
  grep -m1 '^GRUB_DISTRIBUTOR' /etc/default/grub 2>/dev/null || printf 'not set\n'
  printf '\nPanel button rules in the theme:\n'
  grep -n 'panelActivities' "${TARGET_HOME}/.themes"/*/gnome-shell/gnome-shell.css 2>/dev/null | tail -n 8 || printf 'none\n'
  printf '\nCheck lines from this run:\n'
  printf '  failed checks: %s\n' "${CHECKS_FAILED}"
} > "${REPORT_FILE}" 2>&1
chown "${TARGET_USER}" "${REPORT_FILE}" 2>/dev/null || true
say "Report written to ${REPORT_FILE}"

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
printf '\n'
if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  printf 'Notes:\n'
  for w in "${WARNINGS[@]}"; do printf '  - %s\n' "${w}"; done
  printf '\n'
fi
if [[ "${BOOT_RENAME}" != "true" ]]; then
  printf 'The boot menu name was not changed (NORTHSTAR_BOOT_NAME=0).\n'
fi
printf 'Northstar OS %s: done, log out and back in\n' "${NORTHSTAR_VERSION}"
