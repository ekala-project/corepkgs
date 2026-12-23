# GRUB 2 boot loader (legacy BIOS and/or UEFI)
#
# Mirrors the systemd-boot module: system.build.installBootLoader runs
# ../../lib/grub-builder.py, which reads every generation's boot.json,
# copies kernels and initrds to <bootDir>/kernels and writes
# <bootDir>/grub/grub.cfg.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.boot.loader.grub;
  efi = config.boot.loader.efi;

  devices = optional (cfg.device != "") cfg.device ++ cfg.devices;
  biosDevices = filter (d: d != "nodev") devices;

  # Build whose tools (grub-probe, grub-mkconfig, ...) go on the system.
  primaryPackage = if biosDevices != [ ] then cfg.package else cfg.efiPackage;

  builderConfig = pkgs.writeText "grub-builder-config.json" (
    builtins.toJSON {
      inherit (cfg)
        bootDir
        timeout
        default
        configurationLimit
        extraConfig
        extraEntries
        efiSupport
        efiInstallAsRemovable
        bootloaderId
        extraGrubInstallArgs
        ;
      inherit devices;
      distroName = "ekaos";
      storeDir = builtins.storeDir;
      extraKernelParams = cfg.extraKernelParams;
      package = if biosDevices != [ ] then "${cfg.package}" else null;
      target = if biosDevices != [ ] then cfg.package.grubTarget else null;
      efiPackage = if cfg.efiSupport then "${cfg.efiPackage}" else null;
      efiTarget = if cfg.efiSupport then cfg.efiPackage.grubTarget else null;
      # grub-probe of either build works for finding the /boot UUID.
      probePackage = "${primaryPackage}";
      efiSysMountPoint = efi.efiSysMountPoint;
      canTouchEfiVariables = efi.canTouchEfiVariables;
    }
  );

  # grub-install shells out to these; findmnt locates the /boot filesystem,
  # and efibootmgr registers the NVRAM boot entry.
  builderPath = makeBinPath (
    [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.sed
      pkgs.grep
    ]
    ++ optional (cfg.efiSupport && efi.canTouchEfiVariables) pkgs.efibootmgr
  );

in

{
  options.boot.loader.grub = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to enable the GNU GRUB boot loader.

        Use it for machines booting through legacy BIOS (e.g. most cloud
        VMs), or set {option}`efiSupport` to install it on UEFI as well.
      '';
    };

    device = mkOption {
      type = types.str;
      default = "";
      example = "/dev/vda";
      description = ''
        Disk on whose MBR GRUB is installed (BIOS boot). Use "nodev" for a
        UEFI-only install. Shorthand for a single entry in
        {option}`devices`.
      '';
    };

    devices = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [
        "/dev/disk/by-id/wwn-0x500001234567890a"
      ];
      description = ''
        Disks GRUB is installed on for BIOS boot, in addition to
        {option}`device`. "nodev" entries are skipped.
      '';
    };

    package = mkOption {
      type = types.package;
      default = pkgs.grub2;
      defaultText = literalExpression "pkgs.grub2";
      description = "GRUB build used for BIOS (i386-pc) installs.";
    };

    efiPackage = mkOption {
      type = types.package;
      default = pkgs.grub2_efi;
      defaultText = literalExpression "pkgs.grub2_efi";
      description = "GRUB build used for UEFI installs.";
    };

    efiSupport = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to also install GRUB as a UEFI application on
        {option}`boot.loader.efi.efiSysMountPoint`.
      '';
    };

    efiInstallAsRemovable = mkOption {
      type = types.bool;
      default = !efi.canTouchEfiVariables;
      defaultText = literalExpression "!config.boot.loader.efi.canTouchEfiVariables";
      description = ''
        Install GRUB to the removable-media fallback path
        (EFI/BOOT/BOOTX64.EFI) instead of registering an NVRAM boot entry.
      '';
    };

    bootloaderId = mkOption {
      type = types.str;
      default = "ekaos";
      description = "Name of the EFI directory and NVRAM boot entry.";
    };

    bootDir = mkOption {
      type = types.str;
      default = "/boot";
      description = ''
        Directory holding grub/ and the copied kernels. May be a separate
        partition; it must be on a filesystem GRUB can read.
      '';
    };

    timeout = mkOption {
      type = types.int;
      default = 5;
      description = "Seconds before booting the default entry; -1 waits forever.";
    };

    default = mkOption {
      type = types.str;
      default = "0";
      description = "Index or title of the default menu entry.";
    };

    configurationLimit = mkOption {
      type = types.ints.positive;
      default = 20;
      description = "Maximum number of generations listed in the boot menu.";
    };

    extraKernelParams = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = ''
        Kernel parameters added to every GRUB entry, on top of each
        generation's own boot.kernelParams.
      '';
    };

    extraConfig = mkOption {
      type = types.lines;
      default = "";
      example = ''
        serial --unit=0 --speed=115200
        terminal_input serial console
        terminal_output serial console
      '';
      description = "Commands added near the top of grub.cfg.";
    };

    extraEntries = mkOption {
      type = types.lines;
      default = "";
      description = "Extra menu entries added after the default entries.";
    };

    extraGrubInstallArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [ "--modules=part_gpt btrfs" ];
      description = "Extra arguments passed to every grub-install call.";
    };

    extraInstallCommands = mkOption {
      type = types.lines;
      default = "";
      description = "Commands run after GRUB is installed and grub.cfg written.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = devices != [ ];
        message = ''
          boot.loader.grub: set boot.loader.grub.device (or devices), e.g.
          "/dev/vda" for BIOS boot or "nodev" with efiSupport = true.
        '';
      }
      {
        assertion = biosDevices != [ ] || cfg.efiSupport;
        message = "boot.loader.grub: with only \"nodev\" devices, set efiSupport = true.";
      }
      {
        assertion = !config.boot.loader.systemd-boot.enable;
        message = "boot.loader.grub and boot.loader.systemd-boot cannot both be enabled.";
      }
    ];

    system.build.installBootLoader = pkgs.writeScript "install-grub.sh" ''
      #!${pkgs.runtimeShell}
      set -e
      export PATH=${builderPath}:$PATH
      ${pkgs.python3}/bin/python3 -B ${../../lib/grub-builder.py} ${builderConfig} "$@"
      ${cfg.extraInstallCommands}
    '';

    environment.systemPackages = [ primaryPackage ];
  };
}
