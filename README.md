# Northstar OS 1.4

Northstar OS is a macOS-style look for **Ubuntu 24.04 LTS desktop** and **Ubuntu 26.04 LTS
desktop** (GNOME 50, Wayland). It is not a separate operating system and not an ISO.
After you run the setup script, your Ubuntu stays a normal Ubuntu: `apt upgrade`,
software updates and Ubuntu security fixes keep working as before.

The kit is small (under 1 MB of files) and needs no ISO build.

![The Northstar OS default wallpaper](preview-default.png)

## What you need

* A VAIO FS14 (or any 64-bit PC) with Ubuntu 24.04 LTS or 26.04 LTS **desktop**
  installed. Other Ubuntu releases stop the script with a clear error.
* Internet access during setup (about 60 MB of downloads).
* The Ubuntu login session running as your own user. Run the script from a terminal
  inside that desktop session.

## Run it

Download `northstar-kit-1.4.zip` from [Releases](../../releases), then unzip it to a
folder named `northstar-kit` in your home folder:

```
sudo apt install unzip
unzip northstar-kit-1.4.zip -d ~/northstar-kit
```

Open a terminal in that folder and paste one line:

```
cd ~/northstar-kit && sudo ./northstar-setup.sh
```

Then log out and back in. That is all.

The script asks for your password once (sudo). Its first line shows the kit version and
the releases it supports, for example
`Northstar OS 1.4 kit, built 2026-12-10. Supports Ubuntu 24.04 and 26.04 LTS.`
If that line shows an older number, you run an old copy: download the zip again and
unzip it over the old folder. At the end the script prints `done, log out and back in`. If a download or a package is missing, it stops with a clear
`NORTHSTAR ERROR:` message and changes nothing further.

You can run the script again at any time. It overwrites its own files and sets the
same values, so a second run is harmless.

At the end the script prints a check list. It compares the installed star picture with
the kit picture, checks the login screen files, asks the login user which picture it
reads, and checks the boot screen theme. Each line starts with `OK` or `FAIL`. A `FAIL`
line also goes into the notes at the end of the run.

## Release differences handled by the script

The script checks `/etc/os-release` and picks what that release needs:

| | Ubuntu 24.04 (noble) | Ubuntu 26.04 (resolute) |
|---|---|---|
| Dock and tray packages | `gnome-shell-extension-ubuntu-dock`, `gnome-shell-extension-appindicator` | `gnome-shell-ubuntu-extensions` (the two old names are only virtual packages there) |
| Login screen | `com.ubuntu.login-screen` key when it exists | greeter dconf database only |
| Desktop | GNOME 46 | GNOME 50, Wayland only |

Everything else is the same: the same WhiteSur themes, the same dock keys (checked in
the 26.04 schema), the same wallpapers and the same user settings.

## What changes

**Theme and fonts**

* WhiteSur GTK theme (light and dark) in `~/.themes`, with a GTK 4 / libadwaita
  override in `~/.config/gtk-4.0` so modern GNOME apps match.
* WhiteSur icon theme (light and dark) and WhiteSur cursors in `~/.local/share/icons`.
* Inter font for the interface, document text and window titles.
* Window buttons (close, minimize, maximize) move to the left side of the title bar.

**Top bar and dock**

* Apps Menu extension: an application menu at the left of the top bar, with the
  Northstar star as its button. The WhiteSur build runs with `-i simple`, then the
  script replaces `activities.svg` and `activities-white.svg` in both theme folders
  with the star, and adds a rule at the end of the shell stylesheet. No Apple logo is
  used. After the build the script compares the installed picture with the star. If
  they differ, it deletes both theme folders, builds the theme again and checks once
  more. If the star is still missing, it stops with an error.
* Clock in the middle, as GNOME shows it. The script does not move it, because
  GNOME has no setting for that.
* System tray (AppIndicator) stays on.
* WhiteSur shell theme for the top bar.
* Ubuntu Dock moves to the bottom, always visible, fixed icon size (no magnification),
  running dots, click to minimize.

**Wallpapers**

* Four wallpapers in `/usr/share/backgrounds/northstar`:
  `northstar-default.jpg` (2560x1600, the desktop picture by default: a dark night
  sky with the Northstar star), plus `northstar-dark.jpg`, `northstar-light.jpg` and
  `northstar-night.jpg` (1920x1200, made for this kit).
* The default picture is used for the light and the dark scheme, and on the lock
  screen. The light, dark and night pictures are ready to pick in Settings.
* The login screen (GDM) uses `northstar-dark.jpg` and shows `northstar-logo.png`
  instead of the Ubuntu logo. Ubuntu reads the key
  `com.ubuntu.login-screen background-picture-uri` for this. The script writes it in
  three places: `/usr/share/gdm/dconf/92-northstar-wallpaper` (compiled by
  `generate-config`), `/etc/gdm3/greeter.dconf-defaults`, and the login user's own
  settings through `machinectl shell gdm@`.
* The old GNOME keys (`org.gnome.desktop.background`) are set too, so other greeters
  also show the picture.

**Boot screen**

* A Plymouth theme in `/usr/share/plymouth/themes/northstar`: a four point star in
  the middle, with a thin ring that turns around it. The ring is 16 pictures shown in
  turn, so it moves without a gap.
* The theme is selected with `update-alternatives` on `default.plymouth`, then
  `update-initramfs -u -k all` puts it into the boot file.
* If the boot screen fails, Ubuntu still starts. The undo steps bring back the
  Ubuntu theme.

**Boot menu name**

* On by default. To keep the Ubuntu name, use
  `sudo NORTHSTAR_BOOT_NAME=0 ./northstar-setup.sh`.
* The script sets `GRUB_DISTRIBUTOR="Northstar OS"` in `/etc/default/grub`, saves the
  old file as `/etc/default/grub.northstar-backup`, and runs `update-grub`. The boot
  menu then says `Northstar OS` and `Northstar OS, with Linux ...`.
* This changes names only. The menu entries start the same Ubuntu system.
* The undo script puts the old file back. To do it by hand:
  `sudo cp /etc/default/grub.northstar-backup /etc/default/grub && sudo update-grub`.

**Apps**

* Firefox gets the WhiteSur userChrome theme, applied to the profile in the snap or
  native Firefox folder. Start Firefox once before setup so its profile exists.
* GNOME Files (Nautilus) follows the GTK theme and the left-side window buttons.

## Undo

One command puts the standard Ubuntu look back:

```
cd ~/northstar-kit && sudo ./northstar-uninstall.sh
```

The uninstall script does the reverse of the setup, and it is safe to run again:

* resets the theme, icon, cursor, font, window button, clock and colour settings
* resets the dock and turns off the two extensions the setup enabled
* removes the WhiteSur theme, icon and cursor folders and the GTK 4 overrides
* removes the Firefox theme folder and the `chrome` link in each profile
* removes the Northstar OS login entry and logo, then rebuilds the login settings
* unregisters and removes the Northstar OS boot theme, then rebuilds the boot file
* removes `/usr/share/backgrounds/northstar` and `/var/cache/northstar`

It prints `Northstar OS 1.4 removed: log out and back in, then restart the laptop` when
it is finished. Log out and back in, then restart, so the login and boot screens
change too.

The extra packages stay (sassc, fonts-inter, the extensions). To remove part of them:
`sudo apt remove sassc fonts-inter`. On 26.04 do not remove
`gnome-shell-ubuntu-extensions`: it contains the dock and the tray icons.

The kit folder stays on disk. Delete it with `rm -rf ~/northstar-kit`.

## Credits and licence

**Northstar OS kit**

The setup script, the documents, the wallpapers, the Northstar OS name picture and the boot
screen were made for this kit. They are released under the MIT licence. See `LICENSE`.

**Themes and icons: WhiteSur**

The look comes from the free WhiteSur project by Vinceliuice, downloaded and built by
the script:

* [WhiteSur-gtk-theme](https://github.com/vinceliuice/WhiteSur-gtk-theme), MIT licence
* [WhiteSur-icon-theme](https://github.com/vinceliuice/WhiteSur-icon-theme), GPL-3.0 licence
* [WhiteSur-cursors](https://github.com/vinceliuice/WhiteSur-cursors), GPL-3.0 licence
* [WhiteSur-firefox-theme](https://github.com/vinceliuice/WhiteSur-firefox-theme), MIT licence

The script does not copy these files into the kit. It downloads the pinned releases
from GitHub when you run it. The themes stay under their own licences.

**Font**

The Northstar OS name picture was made with the Inter font, which is under the SIL Open Font
Licence 1.1. The font file is not part of this kit. Ubuntu installs Inter from its own
package (`fonts-inter`) for the desktop font.

**Not affiliated**

Northstar OS is not made by, supported by, or approved by Apple or Canonical. It is an
unofficial look for Ubuntu. "Ubuntu" and "GNOME" belong to their owners. The project
does not include any Apple file, logo or font.

**Wallpapers**

The three wallpapers were made for this kit with an image generator and are released
as CC0 (public domain). Use them for anything.

## If something does not apply

* **Theme not visible yet:** log out and back in. GNOME loads themes at login.
* **Top bar menu missing:** log out and back in so GNOME loads the new extensions.
* **Login wallpaper or name unchanged:** reboot. GDM reads these when it starts.
* **Boot screen unchanged:** run `sudo update-initramfs -u -k all`, then reboot.
* **Boot screen looks wrong:** `sudo update-alternatives --config default.plymouth`,
  pick the Ubuntu theme, then `sudo update-initramfs -u -k all`.
* **Firefox looks the same:** close all Firefox windows, then start Firefox again.
* **Script stops at a download:** check the network and run it again. Finished
  downloads are cached in `/var/cache/northstar`.
