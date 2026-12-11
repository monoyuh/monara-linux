.PHONY: all fetch build rootfs kernel initramfs iso run run-nokvm check smoke clean distclean help

# Monara Linux build system. Run targets from the monara/ directory.

all: fetch build iso

fetch:
	@./scripts/fetch.sh

build:
	@./scripts/build.sh

rootfs:
	@./scripts/build-rootfs.sh

kernel:
	@./scripts/build-kernel.sh

initramfs:
	@./scripts/build-initramfs.sh

iso:
	@./iso/mkiso.sh

check:
	@./scripts/check.sh

smoke: iso
	@./scripts/smoke-test.sh

clean:
	rm -rf cache rootfs iso/boot iso/EFI iso/limine.conf
	rm -f monara-*.iso

distclean: clean
	rm -rf sources

run: monara-*.iso
	@echo "==> Booting Monara in QEMU..."
	@ISO=$$(ls monara-*.iso 2>/dev/null | head -1); \
	exec qemu-system-x86_64 -cdrom "$ISO" -m 2048M -smp 2 -display none -serial stdio

run-nokvm: monara-*.iso
	@echo "==> Booting Monara in QEMU (no KVM)..."
	@ISO=$$(ls monara-*.iso 2>/dev/null | head -1); \
	exec qemu-system-x86_64 -cdrom "$ISO" -m 2048M -smp 2 -display none -serial stdio

help:
	@echo "Monara Linux Build System"
	@echo "  make fetch      - Download kernel, runit, Limine"
	@echo "  make build      - Build rootfs, kernel and initramfs"
	@echo "  make iso        - Create the live ISO"
	@echo "  make check      - Syntax/static checks"
	@echo "  make smoke      - Build ISO and boot it in QEMU"
	@echo "  make run        - Boot the ISO in QEMU with serial console"
	@echo "  make clean      - Remove build artifacts"
	@echo ""
	@echo "Overrides: PROFILE=desktop  CPU_BASELINE=x86-64-v3  USE_LTO=1"
