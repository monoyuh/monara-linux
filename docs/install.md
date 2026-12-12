# Installing Monara Linux

These steps describe the planned v0.2 installer flow. Boot the live ISO built with `make iso` (see [build.md](build.md)); to try it without touching a disk first, use `make run`.

## 1. Boot the live ISO

Boot the machine from the ISO in UEFI or BIOS mode. Limine shows the boot menu; select the default Monara entry. The live environment is a minimal, writable Arch userland running under runit.

Log in at the console as `root` (the live image has no password by default). The live root filesystem is temporary: anything you change here is lost on reboot except what the installer copies to the disk.

## 2. Start the installer

```sh
monara-install
```

The installer is interactive. It will:

1. Ask which disk to install to. **Double-check the target** — all data on it will be erased.
2. Create a GPT partition table with:
   - a 1 MiB BIOS boot partition (used by Limine on legacy BIOS firmware),
   - a 512 MiB EFI System Partition (boot, formatted FAT32),
   - an ext4 root partition using the remaining space.
3. Copy the rootfs onto the root partition.
4. Install the kernel, initramfs and Limine onto the EFI partition.
5. Write `limine.conf` and `fstab` using filesystem UUIDs rather than device names.
6. Create a normal (non-root) user and set the user and root passwords.
7. Set hostname, locale and timezone.
8. Populate the pacman keyring so signed packages work on first boot.

`fstab` uses filesystem UUIDs; the boot entry uses the root device path computed by the installer (for example `/dev/sda3`, or `/dev/nvme0n1p3`) because the tiny initramfs cannot yet resolve UUID/PARTUUID reliably. The init script also accepts `UUID=`, `PARTUUID=` and `LABEL=` root parameters if you want to edit `limine.conf` manually.

## 3. First boot

Reboot and remove the ISO (or change the firmware boot order). Limine should load Monara directly from the disk.

At the login prompt, sign in with the normal user created by the installer. The console runs under runit with agetty services on the virtual terminals. Verify the basics:

```sh
pacman -Q | head                  # packages are installed
ip link                           # network interfaces are visible
ping -c 3 archlinux.org           # networking works
```

If the machine does not boot, check that the firmware is in the matching BIOS/UEFI mode and that the EFI partition contains Limine and the kernel. See [architecture.md](architecture.md) for the boot chain and [build.md](build.md) for troubleshooting.

## 4. First update

The installed system uses the standard Arch `core` and `extra` mirrors with normal signature checking, just like Arch:

```sh
sudo pacman -Syu
```

This upgrades the userland in place. On a fresh install this also brings in any package updates released since the ISO was built.

Note that the kernel and initramfs are **not** managed by pacman. If a rebuild includes a newer kernel, rebuild it with `make build` on a build host and copy the new kernel and initramfs into the boot partition, then reboot. Do not rely on `pacman -Syu` to update them.

## 5. Post-install tips

### User and privileges

The installer creates one normal user. Add more users with `useradd -m <name>` and set passwords with `passwd`. The installer adds the new user to `wheel` and enables that group in `sudoers`, so `sudo pacman -Syu` works. Root owns the pacman database.

### Network

Wired networking and common WiFi drivers are included in the kernel. Bring interfaces up with `ip` or use DHCP (`dhcpcd`/`udhcpc`). For persistent configuration, add a service script under `/etc/runit/runsvdir/default/` following the pattern of the existing services in `rootfs-overlay/etc/runit/runsvdir/default/`.

### Desktop profile

The `minimal` profile installs the CLI core. To get X11 with IceWM, a small terminal and a text browser, build with:

```sh
PROFILE=desktop make build
```

and install from that ISO, or add the desktop packages to an existing system with pacman. Start the desktop from the console with `startx` (or add a runit service to launch it at boot). Desktop polish is ongoing; see [ROADMAP.md](../ROADMAP.md).

### Keeping the system small

Because updates come from Arch `core`/`extra`, avoid mixing in unrelated repositories unless you know what they replace. Review `pacman.conf` before large upgrades and keep signature checking enabled.
