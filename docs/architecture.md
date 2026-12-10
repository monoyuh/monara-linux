# Architecture

This document describes the planned v0.2 design: how Monara is assembled at build time and what happens from firmware handoff to a login prompt. It intentionally describes the target design, not the v0.1 prototype internals.

## Build pipeline

`make build` orchestrates three scripts, in order:

1. **`scripts/build-rootfs.sh`** — creates the root filesystem. It writes a real `pacman.conf` and populates the pacman keyring, then uses pacman to install the selected package profile into the rootfs. `rootfs-overlay/` is copied over the result (runit stages, `/etc` defaults, `monara-install`, live-mode files).
2. **`scripts/build-kernel.sh`** — builds a trimmed but hardware-capable kernel from `configs/kernel/`, with modules enabled.
3. **`scripts/build-initramfs.sh`** — builds a tiny initramfs containing busybox, the `/init` script, and only the modules needed to mount the real root.

Related targets:

- `make iso` — `iso/mkiso.sh` packages the kernel, initramfs and rootfs into a Limine ISO that boots on both BIOS and UEFI (see [build.md](build.md)).
- `make run` — boots that ISO in QEMU.
- `make check` — syntax and smoke checks.

The key separation is between the two filesystem images:

| Image | Contents | Lifetime |
| --- | --- | --- |
| initramfs | busybox, `/init`, root-mount modules (e.g. filesystem, block, possibly LVM/RAID/PMEM as needed) | temporary, discarded after boot |
| rootfs | full Arch userland + runit + your packages | the installed system on disk |

### Why the initramfs is not the rootfs

The initramfs exists only to solve a bootstrap problem: the kernel cannot mount the real root until the needed block/filesystem drivers and any disk discovery are available. Keeping those modules in a small initramfs avoids embedding the entire driver set in the kernel and avoids guessing the hardware layout at compile time. It is a throwaway staging environment: it contains no package manager, no services, and no user data. Everything that matters lives in the real root filesystem.

Because it is tiny, it stays fast to load and easy to audit. Its only job is: find the root device, mount it, and hand control over.

### The two initramfs images

`scripts/build-initramfs.sh` produces two archives:

| Image | Used by | Purpose |
| --- | --- | --- |
| `boot/initramfs.gz` | installed systems | tiny bootstrap image; finds and mounts the real root, then `switch_root` |
| `boot/initramfs-live.gz` | live ISO | the complete rootfs in RAM, because a live ISO has no installed root to switch into |

The live ISO passes `root=live`; `/init` recognises that and execs `/sbin/init` directly instead of looking for a disk. The installer copies only the tiny `initramfs.gz` onto the installed system, so updates to the real root are persistent.

## Boot flow

1. **Firmware → Limine.** Limine is installed for BIOS and UEFI and presents the boot menu. Its `limine.conf` is written by the installer with UUID-based root references so boot does not break when device names change.
2. **Limine → kernel + initramfs.** Limine loads the trimmed kernel and the tiny initramfs and passes the kernel command line, including `root=`.
3. **initramfs `/init`.** The init script:
   - mounts `/proc`, `/sys` and `/dev` (via devtmpfs/mdev-style population in busybox),
   - parses `root=` from `/proc/cmdline`. Accepted forms: `UUID=`, `PARTUUID=`, `LABEL=`, or a plain `/dev` path,
   - mounts the real root at `/newroot`,
   - move-mounts the pseudo filesystems into `/newroot`,
   - calls `switch_root /newroot /sbin/init`.

### Why `switch_root` matters

Mounting the real root at `/newroot` is not enough: the running init process still lives on the initramfs, and its current root and working directory keep that initramfs pinned in memory. `switch_root` replaces the current root with `/newroot`, changes to `/`, and then execs `/sbin/init`, so the initramfs can be completely discarded. Without it, the temporary root would never be freed and the real root would not be the process root, breaking paths and services that assume `/` is the real filesystem. This is the precise handoff point between the tiny initramfs environment and the installed system.

## runit stages

After `switch_root`, `/sbin/init` is runit, which runs three stages:

- **`/etc/runit/1`** — one-time system setup (host prerequisites, module loading, system initialization). Blocks until complete.
- **`/etc/runit/2`** — starts `runsvdir` on the service directory (default: `/etc/runit/runsvdir/default`). Each subdirectory is a service with a `run` script and optional `finish` script. This stage is the normal running system.
- **`/etc/runit/3`** — shutdown: stops services, unmounts filesystems, and halts or reboots the machine.

Services are plain scripts under `rootfs-overlay/etc/runit/runsvdir/default/`, such as the agetty login services. There are no unit files and no dependency graph; supervision is per-service and processes are restarted by `runsv`.

## Installed system

The installed disk carries:

- EFI System Partition (512 MiB) with Limine and the kernel/initramfs,
- an ext4 root filesystem with the full Arch userland, runit configuration, `/etc` defaults, and the pacman keyring,
- `limine.conf` and `fstab` written with UUIDs so the system survives device reordering.

`pacman.conf` points at Arch `core` and `extra` with normal signature checking, so `pacman -Syu` upgrades the userland in place. Kernel and initramfs are managed outside pacman: rebuild them with `make build` and install the new files into the boot location.

See [install.md](install.md) for the installer walkthrough and [README.md](../README.md) for the high-level overview.
