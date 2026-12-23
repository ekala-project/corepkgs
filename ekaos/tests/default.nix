# Minimal EkaOS boot tests kept in corepkgs.
#
# The full EkaOS test suite lives in ekapkgs; these only assert that the
# boot paths (kernel, initrd, systemd, systemd-boot, GRUB) work with
# corepkgs' packages.

{
  pkgs ? import ../.. { },
}:

{
  # Basic boot test (systemd-boot)
  simple = pkgs.ekaosTest ./simple.nix;

  # Boot process test
  boot-process = pkgs.ekaosTest ./boot-process.nix;

  # A/B boot partition test (systemd-boot)
  ab-boot = pkgs.ekaosTest ./ab-boot.nix;

  # GRUB on BIOS and UEFI
  grub = pkgs.ekaosTest ./grub.nix;

  # Lightweight boot test (no disk image, 9p nix store)
  boot-to-multiuser = import ./boot-to-multiuser.nix { inherit pkgs; };
}
