# Roadmap

This document tracks the v0.2 foundation and the milestones after it. Every v0.2 item below is implemented and verified by GitHub Actions: clean build, ISO creation, live QEMU smoke boot, automated disk installation and first boot of the installed system. See [README.md](README.md).

## v0.2 — foundation (verified)

Goal: a bootable, installable system that can serve as a daily driver base.

Build system

- [x] `make build` runs `scripts/build-rootfs.sh`, `scripts/build-kernel.sh`, `scripts/build-initramfs.sh` in order
- [x] `scripts/build-rootfs.sh`: pacman installs a package profile into the rootfs using a proper `pacman.conf` and populated keyring
- [x] `scripts/build-kernel.sh`: defconfig-based but hardware-capable kernel, modules enabled
- [x] `scripts/build-initramfs.sh`: tiny initramfs (busybox + init + root-mount modules) plus a full live-rootfs initramfs
- [x] `iso/mkiso.sh`: Limine ISO supporting BIOS and UEFI
- [x] `make iso`, `make run` (QEMU), `make check`, `make smoke`
- [x] Package profiles: `profiles/minimal.packages` and `profiles/desktop.packages`, selectable with `PROFILE=desktop make build`
- [x] Defaults: x86-64-v2 baseline, `-O2`, no LTO; overridable via config

Boot and init

- [x] Limine loads kernel + initramfs; live mode uses the full rootfs image, installed systems use the tiny one
- [x] initramfs `/init` parses `root=` (`UUID=`, `PARTUUID=`, `LABEL=`, `/dev` path, or `live`), mounts the real root at `/newroot`, move-mounts pseudo filesystems, and calls `switch_root /newroot /sbin/init`
- [x] runit stages: `/etc/runit/1` (setup), `/2` (runsvdir services), `/3` (shutdown)

Install and updates

- [x] `monara-install`: pick disk, create GPT (1M BIOS boot + 512M EFI + ext4 root), copy rootfs, install kernel/initramfs/Limine for BIOS and UEFI, write UUID-based `limine.conf` and `fstab`
- [x] Installer creates a normal user + passwords and sets hostname, locale, timezone
- [x] Installer copies the populated pacman keyring into the installed system
- [x] `pacman.conf` points at Arch `core`/`extra` with normal signature checking; `pacman -Syu` works on installed systems

Kernel config

- [x] defconfig-based, modules enabled
- [x] Keeps cgroups, namespaces, FUSE/overlayfs, common GPU/sound/WiFi drivers
- [x] Strips debug/tracing options

Docs and CI

- [x] Documentation for architecture, install, build, and quick start
- [x] CI builds ISO and smoke-boots it in QEMU before upload
- [x] Artifacts on pull requests, GitHub Releases on tags

## v0.3 — desktop polish

- [ ] First-class desktop profile: sensible openbox config, terminal, browser defaults
- [ ] Display manager / login flow without systemd
- [ ] Audio (PipeWire or PulseAudio) and WiFi setup under runit
- [ ] Power management, suspend/resume, and laptop defaults
- [ ] Installer options for desktop profile and additional users

## v0.4 — release tooling and mirrors

- [ ] Tagged `v0.2+` releases with signed checksums
- [ ] Hosted package/download mirrors and a release index
- [ ] Upgrade notes and migration guidance between releases
- [ ] First successful end-to-end build of the desktop profile

## v1.0 — stable

- [ ] Stable daily-driver release: documented hardware support, update policy, and recovery path
- [ ] Reproducible builds verified from clean containers
- [ ] Installer tested across BIOS/UEFI and common disk layouts
- [ ] Frozen defaults and a published support lifecycle
