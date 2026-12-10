# Northstar OS 1.4 - release notes

Released 2026-12-10. First public release.

## What it is

A macOS-style look for Ubuntu 24.04 LTS and Ubuntu 26.04 LTS desktop. One script,
run with sudo after a normal Ubuntu install. It is not an ISO and not a new operating
system. Ubuntu updates and security fixes keep working.

## What it changes

* WhiteSur GTK theme (light and dark), icons and cursors.
* Inter font, window buttons on the left.
* Northstar star at the left of the top bar, with the app menu, and tray icons on
  the right.
* Ubuntu Dock at the bottom, always visible, no icon magnification.
* Four Northstar OS wallpapers. `northstar-default.jpg` (2560x1600) is the desktop
  picture: a dark night sky with a starfield and the Northstar star. The light, dark
  and night pictures come with it. The login screen uses the dark picture.
* Northstar OS name on the login screen, instead of the Ubuntu logo.
* Northstar OS boot screen: a four point star with a thin ring that turns around it.
* The boot menu says `Northstar OS` instead of `Ubuntu`. Keep the Ubuntu name with
  `sudo NORTHSTAR_BOOT_NAME=0 ./northstar-setup.sh`. The setup saves the old file as
  `/etc/default/grub.northstar-backup`, and the undo script puts it back.
* WhiteSur theme for Firefox and for GNOME Files.

## Release support

* Ubuntu 24.04 (noble) and 26.04 (resolute). Other releases stop with a clear error.
* The script picks the right packages for each release. Ubuntu 26.04 moved the dock
  and the tray icons into `gnome-shell-ubuntu-extensions`.
* The login screen settings use the GDM greeter settings file, which works on both
  releases. The boot screen uses Plymouth and `update-alternatives`.

## Safety

* The script stops on a missing package or a failed download, and says what to fix.
* It is safe to run again.
* It prints `Northstar OS 1.4: done, log out and back in` when it is finished.
* One command takes it off again: `sudo ./northstar-uninstall.sh`. The script reverses
  every change, including the login and boot screens. It is safe to run again.
* The boot screen can be reverted on its own with
  `sudo update-alternatives --config default.plymouth`.

## Known limits

* The kit was tested on one laptop: a VAIO FS14 with Ubuntu 26.04 LTS.
* No Apple logo is used. The top bar button and the boot screen carry the Northstar
  star, which was drawn for this kit.
* Ubuntu 24.04 was checked against its package list, but not run on a 24.04 machine.
* A large Ubuntu upgrade can reset some settings. Run the setup again after such an
  upgrade.
* The boot screen shows after the boot file is rebuilt, and the login screen after a
  restart.

## Licence

MIT. See `LICENSE`. The themes come from the WhiteSur project by Vinceliuice and stay
under their own licences. Credits are in `README.md`.
