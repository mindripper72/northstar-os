# Northstar OS ISO notes

Northstar OS 1.4 is delivered as a setup kit, not an ISO. This file explains how to build a
real installable ISO later, when there is enough disk space and time, reusing
`northstar-setup.sh`.

## Why the ISO was not built here

A full Ubuntu remaster needs about **25 GB free** and **1 to 2 hours**. The earlier
attempt stopped because the disk was almost full. The kit needs less than 1 MB.

## What an ISO must do (read this first)

`northstar-setup.sh` is made for an **installed** Ubuntu with a logged-in GNOME session.
It uses `sudo`, `gsettings`, `machinectl` and the user's desktop session. It cannot
theme the live session from inside the ISO, and it cannot run during the install.

So the ISO is a normal Ubuntu installer plus the kit, and Northstar OS is applied after
install with the same one command. An ISO cannot skip this step unless you rewrite the
script to run inside the image build (system-wide themes, per-user defaults in
`/etc/skel`), which is more work and harder to keep correct.

## What you need

* 25 GB free disk space (about 40 GB to keep the ISO and the build folder).
* Ubuntu 24.04 LTS ISO:
  `https://releases.ubuntu.com/24.04/ubuntu-24.04.5.1-desktop-amd64.iso`
  (checked: HTTP 200 on 2026-12-10).
  For 26.04 use `https://releases.ubuntu.com/26.04/ubuntu-26.04.1-desktop-amd64.iso`
  and `--distribution resolute` in `lb config` (also HTTP 200 on 2026-12-10).
* Packages from the Ubuntu archive (all checked in `noble` and in `resolute`):

```
sudo apt install live-build squashfs-tools xorriso qemu-system-x86 ovmf
```

* A USB stick of 8 GB or more for testing.

## Build the ISO again, with the kit inside

1. Copy the kit into a build folder:

```
mkdir -p ~/northstar-iso && cd ~/northstar-iso
cp -r /path/to/northstar-kit ./kit
```

2. Create a live-build configuration. The goal is a normal Ubuntu 24.04 desktop image
   with the kit at `/opt/northstar-kit` and the packages the script needs, so setup works
   without downloads on the target machine:

```
lb config --mode ubuntu --distribution noble --architecture amd64 \
  --archive-areas "main restricted universe multiverse" \
  --binary-images iso-hybrid \
  --bootappend-live "boot=live components quiet splash"
```

3. In `config/package-lists/northstar.list.chroot`, list the packages from
   `northstar-setup.sh`: `sassc`, `fonts-inter`, `dconf-cli`, `libglib2.0-bin`,
   `gtk-update-icon-cache`, `libxml2-utils`, `gnome-shell-extensions`,
   `systemd-container`, `curl`, `xz-utils`, and then either
   `gnome-shell-extension-appindicator` plus `gnome-shell-extension-ubuntu-dock`
   (24.04) or `gnome-shell-ubuntu-extensions` (26.04).

4. In `config/hooks/normal/0100-northstar.hook.chroot`, copy the kit and add a launcher:

```
install -d /opt/northstar-kit
cp -r /path/to/northstar-kit/. /opt/northstar-kit/
chmod +x /opt/northstar-kit/northstar-setup.sh
```

Create `/usr/share/applications/northstar-setup.desktop` with
`Name=Finish Northstar OS setup` and
`Exec=gnome-terminal -- bash -c "sudo /opt/northstar-kit/northstar-setup.sh; read -r"`.

5. Build:

```
sudo lb build
```

This makes `live-image-amd64.hybrid.iso`. Expect the build to take 1 to 2 hours and
to need most of the 25 GB.

6. Test it in QEMU with UEFI firmware before you write a USB stick:

```
qemu-img create -f qcow2 northstar-test.qcow2 30G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 \
  -bios /usr/share/ovmf/OVMF.fd \
  -cdrom live-image-amd64.hybrid.iso \
  -drive file=northstar-test.qcow2,if=virtio
```

Check that the installer starts in UEFI mode, that Wi-Fi and the trackpad work, and
that the installed system boots.

7. Write the ISO to a USB stick (replace `sdX` with your stick, not a partition):

```
sudo dd if=live-image-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

8. Install Ubuntu from the stick, then run the setup with one command:

```
sudo /opt/northstar-kit/northstar-setup.sh
```

## Notes and limits

* The script detects the release itself. An image made from the 26.04 archive works
  with the same `northstar-setup.sh`; do not change the script for the ISO.

* live-build is the Debian/Ubuntu image tool; it is in the Ubuntu 24.04 archive, but
  this ISO path was **not tested** in this project. Test it in QEMU first.
* The script needs the downloaded themes. Pre-installing `sassc` only removes one
  download; the WhiteSur tarballs still come from GitHub on first run.
* If you want the themes inside the image, run the WhiteSur installers in the chroot
  with `-d /usr/share/themes` and add icons to `/usr/share/icons`, then set the
  GTK theme system-wide with a file in `/etc/dconf/db/local.d/` plus `dconf update`.
  Keep the per-user part (dock, extensions, Firefox) in the setup script.
* Ubuntu 24.04 updates and security fixes stay active on the installed system. The ISO
  only fixes the starting point; the installed system still updates itself.
