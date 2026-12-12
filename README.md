# Monara Linux

Monara Linux is a minimal, low-memory, high-performance Linux distribution. It combines an Arch userland (pacman, rolling updates from Arch `core` and `extra`) with [runit](https://voidlinux.org/) as the init system, a trimmed custom kernel, compressed RAM swap (zram), Mesa runtime tuning, IceWM as the desktop, and the Limine bootloader for both BIOS and UEFI.

It is a small system that stays small: no systemd, no source-build toolchain on the target, no immutable image to work around. You get a normal, writable Arch-style userspace that you can update with `pacman -Syu`, booted by a small initramfs and managed by runit services.

> Status: v0.2 is verified by CI: the ISO builds, boots into the live environment, installs to a disk, and the installed system boots to a login prompt on serial and VGA consoles. Download the ISO from the latest passing GitHub Actions run until a tagged release is published. See [ROADMAP.md](ROADMAP.md).

## Goals

- **Daily-driver capable.** A writable root filesystem, normal users, networking, and rolling Arch package updates.
- **Arch userland.** Real pacman, real Arch `core`/`extra` packages, normal signature checking. `pacman -Syu` works on installed systems.
- **No systemd.** runit handles stage 1 setup, stage 2 services, and stage 3 shutdown. Service definitions are plain run scripts.
- **Small and understandable.** A minimal kernel, a tiny initramfs (busybox + init + root-mount modules only), and a build pipeline made of shell scripts you can read.
- **Low memory, high performance.** zram swap by default, Mesa runtime tuning, an IceWM desktop profile with no heavy browser, and a kernel with debug/tracing stripped.
- **Reproducible, compatible defaults.** x86-64-v2 baseline, `-O2`, no LTO by default; overridable in config.

## Non-goals

- **Not a systemd drop-in.** Monara is not a compatible replacement for a systemd system or its unit files; it is a different init model.
- **Not source-based.** Unlike Gentoo, packages are built elsewhere and installed as binaries with pacman. The target does not compile its base system.
- **Not an immutable or rescue-only appliance.** The root filesystem is writable and the system is meant to be used, updated, and customized in place.

## Quick start

Prerequisites are an Arch host (or the CI container), QEMU, and the usual ISO/kernel tools. See [docs/build.md](docs/build.md) for the full list.

```sh
make build                    # build rootfs + kernel + initramfs (minimal profile)
PROFILE=desktop make build    # same, with X11 + IceWM (low-memory desktop)
make iso                      # produce monara-0.2.0.iso in the repo root
make run                      # boot that ISO in QEMU
```

The live ISO carries the full rootfs in an initramfs, so it needs about 3 GB of RAM to boot; the installed system boots a tiny 3 MB initramfs and uses zram swap, so it is much lighter. Boot the live ISO, log in, and run `monara-install` to install to a disk. The installer creates a GPT disk with a 1 MiB BIOS boot partition, a 512 MiB EFI partition and an ext4 root, copies the rootfs, installs the kernel, initramfs and Limine for both BIOS and UEFI, writes UUID-based `limine.conf` and `fstab`, creates a normal user and passwords, and sets hostname, locale and timezone. Step-by-step details are in [docs/install.md](docs/install.md).

## Repository layout

```
config                  top-level build configuration (CPU baseline, version, options)
Makefile                make targets: build, iso, run, check, clean
scripts/                rootfs, kernel and initramfs build scripts
configs/kernel/         kernel configuration (defconfig-based, modules enabled)
profiles/               package profiles: minimal.packages, desktop.packages
rootfs-overlay/         files copied into the rootfs (runit stages, /etc, installer)
iso/                    Limine ISO generation (mkiso.sh, limine.conf template)
branding/               ASCII logos and other branding assets
docs/                   this documentation
```

For how the pieces fit together at boot and build time, see [docs/architecture.md](docs/architecture.md).

## How updates work

`rootfs-overlay/etc/pacman.conf` points at the standard Arch `core` and `extra` mirrors with normal signature checking and a populated keyring. On an installed system:

```sh
sudo pacman -Syu
```

upgrades the userland in place, the same as on Arch. Because the kernel and initramfs are installed as files on the boot partition rather than managed by pacman, kernel updates are a manual step: rebuild with `make build` and copy the new kernel/initramfs into place (see [docs/build.md](docs/build.md)).

## Contributing

Contributions are welcome. Please read [ROADMAP.md](ROADMAP.md) for the current phase and open an issue before large changes so work is not duplicated. Keep changes focused, test with `make check` and `make run`, and note that these docs describe the planned v0.2 design — update them alongside code changes.

## License

The Monara Linux build system is licensed under GPL-3.0-or-later. The canonical license text is in [LICENSE](LICENSE). Individual bundled packages and the kernel keep their own upstream licenses.
