**Northstar OS 1.4 - a macOS-style desktop for Ubuntu 24.04 and 26.04 LTS**

Northstar OS is not an ISO and not a new operating system. It is a small kit that you
run once on a normal Ubuntu desktop. It changes the look and keeps Ubuntu updates and
security fixes.

### What you get

- WhiteSur GTK theme (light and dark), icons and cursors, and the Inter font.
- Window buttons on the left, like macOS.
- Northstar star at the left of the top bar, with the app menu. Tray icons on the
  right. Clock stays in the middle.
- Ubuntu Dock at the bottom, always visible, no icon magnification.
- Four wallpapers. The default is a dark night sky with a starfield and the Northstar
  star (2560x1600). A dark, a light and a night picture come with it.
- Login screen with the Northstar picture and the Northstar OS name, instead of the
  Ubuntu logo.
- Boot screen: the Northstar star with a thin ring that turns around it while Ubuntu
  starts.
- Firefox and GNOME Files follow the same look.
- The boot menu says "Northstar OS" instead of "Ubuntu".

### Install

1. Download `northstar-kit-1.4.zip` and copy it to your home folder.
2. Open a terminal in that folder.
3. Type these three lines, one at a time:

        sudo apt install unzip
        unzip northstar-kit-1.4.zip -d northstar-kit
        cd ~/northstar-kit && sudo ./northstar-setup.sh

It takes 5 to 15 minutes and can look stuck while it builds the theme. Wait. At the
end it prints a check list and `Northstar OS 1.4: done, log out and back in`.
Log out and log in again.

The script stops with a clear error if a package or a download is missing. It is safe
to run again.

### Boot menu name

The setup renames the boot menu entries to "Northstar OS" and
"Northstar OS, with Linux ...". It saves the old file as
`/etc/default/grub.northstar-backup` and then runs `update-grub`. This changes names
only.

To keep the Ubuntu name, run the setup with the flag set to 0:

        cd ~/northstar-kit && sudo NORTHSTAR_BOOT_NAME=0 ./northstar-setup.sh

To undo just this change:

        sudo cp /etc/default/grub.northstar-backup /etc/default/grub && sudo update-grub

### Undo everything

        cd ~/northstar-kit && sudo ./northstar-uninstall.sh

This puts the standard Ubuntu look, login screen and boot screen back, and restores the
boot menu name. Then log out and restart the laptop.

### Requirements

- Ubuntu 24.04 LTS or Ubuntu 26.04 LTS desktop, installed, with a desktop session.
  Other releases stop with a clear error.
- Ubuntu's main and universe repositories.
- An internet connection on the first run. Theme downloads are kept in
  `/var/cache/northstar`.
- Start Firefox once before the setup, so it has a profile to change.

### Notes and limits

- The login screen uses the Ubuntu key `com.ubuntu.login-screen background-picture-uri`.
  The setup writes it in three places.
- The top bar star is written into both WhiteSur theme folders, plus a rule at the end
  of the shell stylesheet. If the theme keeps its old picture, the setup builds the
  theme again and checks once more. If the star is still missing, it stops with an
  error.
- The firmware boot list (UEFI) can still show `ubuntu`. The setup does not change it.
- The setup writes `~/northstar-report.txt` with the facts it needs for support.
- Install tested on Ubuntu 26.04. The 24.04 path is in the script, but no 24.04
  install was watched end to end.

### Asset

- `northstar-kit-1.4.zip` - 636690 bytes (622 KiB)
- SHA-256: `aee7a113e4133cad92b39e03487ef562758b6aa0148bd359bbe56bd7c12e941e`

### Licence

MIT. See `LICENSE`. The WhiteSur themes are downloaded under their own licences and
stay under them.

Built 2026-12-10.
