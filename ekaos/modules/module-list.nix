# Minimal EkaOS module set kept in corepkgs for boot testing only.
#
# EkaOS lives in ekapkgs (https://github.com/ekala-project/ekapkgs); this
# subset exists so corepkgs CI can assert that the kernel, initrd, systemd,
# systemd-boot and GRUB boot paths keep working with corepkgs' packages.
# Do not add new feature modules here -- add them to ekapkgs instead.
[
  # Boot
  ./boot/kernel.nix
  ./boot/initrd.nix
  ./boot/stage-2.nix
  ./boot/systemd-boot.nix
  ./boot/grub.nix
  ./boot/modprobe.nix
  ./boot/ab-boot.nix
  ./boot/ab-slot-status.nix
  ./boot/bootspec.nix

  # Hardware
  ./hardware/firmware.nix

  # System
  ./system/toplevel.nix
  ./system/pins.nix
  ./system/package-manifest.nix
  ./system/activation.nix
  ./system/switch-units.nix
  ./system/etc.nix
  ./system/logind.nix

  # Tasks
  ./tasks/filesystems.nix
  ./tasks/swap.nix
  ./tasks/timers.nix
  ./tasks/tmpfiles.nix

  # Config
  ./config/users-groups.nix
  ./config/locale.nix
  ./config/shell-environment.nix
  ./config/systemd-units.nix
  ./config/sysctl.nix
  ./config/nsswitch.nix
  ./config/nix-daemon.nix
  ./config/nixpkgs.nix
  ./config/user-services.nix

  # Networking
  ./networking.nix
  ./network-interfaces.nix
  ./networking/firewall.nix
  ./networking/nftables.nix
  ./networking/iproute2.nix

  # Security
  ./security/pam.nix
  ./security/wrappers

  # Services
  ./services/dbus.nix
  ./services/getty.nix
  ./services/journald.nix
  ./services/resolved.nix
  ./services/timesyncd.nix
  ./services/networking/dhcpcd.nix
  ./services/networking/sshd.nix
  ./services/hardware/udev.nix
  ./services/hardware/fprintd.nix # read by security/pam.nix

  # Service management
  ./services.nix
  ./service-managers/systemd.nix

  # Miscellaneous
  ./misc/assertions.nix
  ./misc/ids.nix
  ./misc/defaults.nix

  # Virtualisation
  ./virtualisation/qemu-guest-agent.nix
  ./virtualisation/qemu-vm.nix
]
