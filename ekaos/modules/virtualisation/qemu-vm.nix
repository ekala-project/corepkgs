# QEMU VM configuration for ekaos
# Simplified VM module for testing bootable systems

{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.virtualisation;
  grub = config.boot.loader.grub;

  # Build the disk image
  diskImage = import ../../lib/make-disk-image.nix {
    inherit config lib pkgs;

    format = "qcow2";
    # BIOS: one MBR partition; GRUB's core image goes in the gap before it.
    partitionTableType = if cfg.useEFIBoot then "efi" else "legacy";
    diskSize = toString cfg.diskSize;
    additionalSpace = "512M";
    installBootLoader = true;
    touchEFIVars = false; # LKL doesn't support EFI, vars created at runtime
    label = config.system.ekaos.label;
    inherit (cfg) additionalPaths;
  };

  # QEMU command builder
  qemuCmd = ''
    #!${pkgs.runtimeShell}
    set -e

    # Paths
    DISK_IMAGE="${diskImage}/ekaos.qcow2"

    # Check if disk image exists
    if [ ! -f "$DISK_IMAGE" ]; then
      echo "Error: Disk image not found at $DISK_IMAGE"
      exit 1
    fi

    # QEMU arguments
    QEMU_OPTS=(
      -name "${config.system.ekaos.label}"
      -m ${toString cfg.memorySize}
      -smp ${toString cfg.cores}
      -machine type=q35,accel=kvm:tcg
      -cpu max
    )
    OWN_STATE_DIR=
  ''
  + optionalString cfg.useEFIBoot ''
    EFI_VARS_TEMPLATE="${diskImage}/efi-vars.fd"
    OVMF_CODE="${pkgs.OVMF.firmware}"

    # Create a writable copy of EFI vars
    # (EFI vars must be writable, but files in /nix/store are read-only).
    # With EKAOS_VM_STATE_DIR set, the caller owns that directory and its
    # cleanup; otherwise a temporary directory is removed when QEMU exits.
    if [ -n "''${EKAOS_VM_STATE_DIR:-}" ]; then
      EFI_VARS_DIR="$EKAOS_VM_STATE_DIR"
    else
      EFI_VARS_DIR=$(mktemp -d "''${TMPDIR:-/tmp}/ekaos-efi-vars.XXXXXX")
      OWN_STATE_DIR=1
    fi
    EFI_VARS="$EFI_VARS_DIR/efi-vars.fd"

    if [ -f "$EFI_VARS_TEMPLATE" ]; then
      cp "$EFI_VARS_TEMPLATE" "$EFI_VARS"
      chmod u+w "$EFI_VARS"
    else
      # If template doesn't exist, create an empty EFI vars file
      # using OVMF's vars template
      cp "${pkgs.OVMF.variables}" "$EFI_VARS"
      chmod u+w "$EFI_VARS"
    fi

    # UEFI firmware (pflash drives)
    QEMU_OPTS+=(
      -drive if=pflash,format=raw,unit=0,readonly=on,file="$OVMF_CODE"
      -drive if=pflash,format=raw,unit=1,file="$EFI_VARS"
    )
  ''
  + ''

    # Main disk (snapshot mode for read-only nix store files)
    QEMU_OPTS+=(
      -drive file="$DISK_IMAGE",if=none,id=drive0,format=qcow2,snapshot=on
      -device virtio-blk-pci,drive=drive0
    )

    # Network (user-mode)
    ${optionalString cfg.enableNetwork ''
      QEMU_OPTS+=(
        -device virtio-net-pci,netdev=net0
        -netdev user,id=net0
      )
    ''}

    # Serial console
    ${optionalString cfg.serialConsole ''
      QEMU_OPTS+=(
        -serial mon:stdio
        -nographic
      )
    ''}

    # Graphics (if not using serial console)
    ${optionalString (!cfg.serialConsole) ''
      QEMU_OPTS+=(
        -vga std
        -display ${cfg.displayType}
      )
    ''}

    # Additional QEMU options
    ${cfg.qemuOptions}

    echo "Starting ekaos VM..."
    echo "Disk: $DISK_IMAGE"
    echo "Firmware: ${if cfg.useEFIBoot then "UEFI (EFI vars: $EFI_VARS)" else "BIOS"}"
    echo ""

    if [ -z "$OWN_STATE_DIR" ]; then
      exec ${pkgs.qemu}/bin/qemu-system-x86_64 "''${QEMU_OPTS[@]}"
    fi

    # Not exec'd so the temporary state directory can be removed afterwards.
    trap 'rm -rf "$EFI_VARS_DIR"' EXIT
    ${pkgs.qemu}/bin/qemu-system-x86_64 "''${QEMU_OPTS[@]}"
  '';

  runVM = pkgs.writeScript "run-${config.system.ekaos.label}-vm" qemuCmd;

in

{
  options = {
    virtualisation = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Enable VM build targets.";
      };

      memorySize = mkOption {
        type = types.int;
        default = 2048;
        description = "Memory size in MB for the VM.";
      };

      useEFIBoot = mkOption {
        type = types.bool;
        default = !(grub.enable && !grub.efiSupport);
        defaultText = literalExpression "!(config.boot.loader.grub.enable && !config.boot.loader.grub.efiSupport)";
        description = ''
          Boot the VM through UEFI (OVMF) from a GPT disk with an ESP.
          When false, it boots through BIOS (SeaBIOS) from an MBR disk,
          which needs a BIOS boot loader such as GRUB on /dev/vda.
        '';
      };

      cores = mkOption {
        type = types.int;
        default = 2;
        description = "Number of CPU cores for the VM.";
      };

      diskSize = mkOption {
        type = types.int;
        default = 8192;
        description = "Disk size in MB.";
      };

      additionalPaths = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = ''
          Store paths to copy into the disk image's store, with their
          closures, beyond the system itself.
        '';
      };

      enableNetwork = mkOption {
        type = types.bool;
        default = true;
        description = "Enable network in the VM (user-mode networking).";
      };

      serialConsole = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Use serial console instead of graphical display.
          Useful for headless testing.
        '';
      };

      displayType = mkOption {
        type = types.str;
        default = "gtk";
        description = "QEMU display type (gtk, sdl, vnc, etc.).";
      };

      qemuOptions = mkOption {
        type = types.lines;
        default = "";
        description = "Additional QEMU command line options.";
        example = ''
          QEMU_OPTS+=(-cdrom /path/to/cd.iso)
        '';
      };
    };

    system.build.diskImage = mkOption {
      type = types.package;
      internal = true;
      description = "QEMU disk image for the system.";
    };

    system.build.vm = mkOption {
      type = types.package;
      internal = true;
      description = "Script to run the system in a VM.";
    };
  };

  config = mkIf cfg.enable {
    # The VM disk image is built with installBootLoader = true, which needs
    # a bootloader that provides system.build.installBootLoader.
    boot.loader.systemd-boot.enable = mkDefault (!grub.enable);

    assertions = [
      {
        assertion = cfg.useEFIBoot || grub.enable;
        message = "virtualisation.useEFIBoot = false needs boot.loader.grub.enable.";
      }
    ];

    # The kernel builds virtio and ext4 as modules, so the root filesystem of
    # the disk image can only be mounted from an initrd. The image's root
    # filesystem UUID is make-disk-image's deterministic default.
    boot.initrd.availableKernelModules = [
      "virtio_pci"
      "virtio_blk"
      "ext4"
    ];

    boot.kernelParams = [
      "root=UUID=F222513B-DED1-49FA-B591-20CE86A2FE7F"
    ]
    ++ optionals cfg.serialConsole [
      # The last console= becomes /dev/console, so put the serial port
      # last: unit output sent to the console then reaches the boot log.
      "console=tty1"
      "console=ttyS0,115200"
    ];

    # Build targets for VM
    system.build = {
      diskImage = diskImage;
      vm = runVM;
    };
  };
}
