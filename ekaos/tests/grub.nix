# GRUB boot test
# Boots one VM through BIOS (SeaBIOS, MBR disk, GRUB in the MBR gap) and one
# through UEFI (OVMF, GRUB on the ESP's removable-media path), each with a
# GRUB that make-disk-image installed via switch-to-configuration. On the
# BIOS machine it then adds a generation and checks that the installer
# rewrites grub.cfg without reinstalling GRUB.

{ pkgs, ... }:

let
  # A second generation: the same system under a new store path, whose
  # bootspec points at itself (see ab-boot.nix).
  secondGeneration =
    toplevel:
    pkgs.runCommand "ekaos-system-gen2" { nativeBuildInputs = [ pkgs.jq ]; } ''
      cp -a ${toplevel} $out
      chmod u+w $out
      rm $out/boot.json
      jq --arg old ${toplevel} --arg new $out \
        'walk(if type == "string" and startswith($old) then $new + .[($old | length):] else . end)' \
        ${toplevel}/boot.json > $out/boot.json
    '';

  serialMenu = ''
    serial --unit=0 --speed=115200
    terminal_input serial console
    terminal_output serial console
  '';
in
{
  name = "grub";

  meta.description = "Boot through GRUB on BIOS and UEFI and regenerate grub.cfg";

  nodes = {
    bios =
      { config, ... }:
      {
        boot.loader.grub = {
          enable = true;
          device = "/dev/vda";
          timeout = 1;
          extraConfig = serialMenu;
        };
        virtualisation.additionalPaths = [ (secondGeneration config.system.build.toplevel) ];
      };

    uefi = {
      boot.loader.grub = {
        enable = true;
        device = "nodev";
        efiSupport = true;
        timeout = 1;
        extraConfig = serialMenu;
      };
    };
  };

  testScript =
    nodes:
    let
      installer = nodes.bios.config.system.build.installBootLoader;
      gen2 = secondGeneration nodes.bios.config.system.build.toplevel;
    in
    ''
      # -- BIOS --
      bios.start()
      bios.wait_for_unit("multi-user.target")

      # GRUB's linux command prepends BOOT_IMAGE=<kernel path>; systemd-boot
      # and direct kernel boot do not.
      cmdline = bios.succeed("cat /proc/cmdline")
      print(f"bios cmdline: {cmdline}")
      assert "BOOT_IMAGE=/boot/kernels/" in cmdline, cmdline
      bios.fail("test -d /sys/firmware/efi")

      bios.succeed("test -f /boot/grub/i386-pc/core.img")
      bios.succeed("test -f /boot/grub/fonts/unicode.pf2")
      bios.succeed("grep -q \"menuentry 'ekaos - \" /boot/grub/grub.cfg")
      bios.succeed("grep -q 'search --no-floppy --fs-uuid --set=root' /boot/grub/grub.cfg")
      bios.succeed("grub-script-check /boot/grub/grub.cfg")

      # Every file grub.cfg loads must exist below /boot.
      bios.succeed(
          "for f in $(awk '$1 == \"linux\" || $1 == \"initrd\" {print $2}' /boot/grub/grub.cfg); do"
          " test -f \"$f\" || { echo missing $f; exit 1; }; done"
      )

      # A new generation shows up in the menu; the install state is unchanged,
      # so grub-install must not run again.
      bios.succeed("nix-env -p /nix/var/nix/profiles/system --set ${gen2}")
      out = bios.succeed("${installer} ${gen2} 2>&1")
      print(out)
      assert "grub-install" not in out, "GRUB was reinstalled although nothing changed"
      bios.succeed("grep -q 'Generation 2 ' /boot/grub/grub.cfg")
      bios.succeed("grep -q 'Generation 1 ' /boot/grub/grub.cfg")
      bios.succeed("grub-script-check /boot/grub/grub.cfg")

      # Forcing a reinstall runs grub-install against the disk.
      out = bios.succeed("EKAOS_INSTALL_BOOTLOADER=1 ${installer} ${gen2} 2>&1")
      print(out)
      assert "grub-install" in out, "EKAOS_INSTALL_BOOTLOADER did not reinstall GRUB"
      bios.succeed("grub-script-check /boot/grub/grub.cfg")

      # The driver discards disk writes when a VM restarts, so the rewritten
      # disk is not booted again here.
      bios.shutdown()

      # -- UEFI --
      uefi.start()
      uefi.wait_for_unit("multi-user.target")
      cmdline = uefi.succeed("cat /proc/cmdline")
      print(f"uefi cmdline: {cmdline}")
      assert "BOOT_IMAGE=" in cmdline, cmdline
      uefi.succeed("test -d /sys/firmware/efi")
      uefi.shutdown()
    '';
}
