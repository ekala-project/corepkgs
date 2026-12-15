# Top-level system builder
# Creates the system closure derivation
{
  config,
  lib,
  pkgs,
  extendModules,
  ...
}:

with lib;

let
  # Version of the contract between this toplevel and the ekaos switch
  # engine. The engine refuses toplevels with a version it does not know.
  switchContractVersion = 1;

  ukiEnabled = builtins.elem "uki" config.boot.loader.efi.type;
  systemdBootEnabled = config.boot.loader.systemd-boot.enable or false;

  # The initrd is referenced straight from its own store path, so
  # generations sharing an initrd also share its copy on the ESP.
  initrdFile = "${config.system.build.initrd}/initrd";

  # Generate bootspec (boot.json) for the system
  bootspecJson = pkgs.writeText "bootspec.json" (
    builtins.toJSON (
      recursiveUpdate (
        {
          "org.nixos.bootspec.v1" = {
            system = pkgs.stdenv.hostPlatform.system;
            kernel = "${config.boot.kernelPackages.kernel}/${config.system.boot.loader.kernelFile}";
            kernelParams = config.boot.kernelParams;
            init = "@init@"; # Will be substituted
            toplevel = "@toplevel@"; # Will be substituted
            label = config.system.ekaos.label;
            initrd = initrdFile;
          };
        }
        // {
          "org.nixos.specialisation.v1" = { };
        }
        // optionalAttrs systemdBootEnabled {
          "org.nixos.systemd-boot" = {
            sortKey = config.boot.loader.systemd-boot.sortKey;
          }
          // optionalAttrs ukiEnabled {
            uki = "@uki@"; # Will be substituted
          };
        }
      ) config.boot.bootspec.extensions
    )
  );

  # Fill in the paths only known once $out exists
  bootspecFilter = concatStringsSep " | " (
    [
      ''."org.nixos.bootspec.v1".toplevel = $toplevel''
      ''."org.nixos.bootspec.v1".init = $init''
    ]
    ++ optional (systemdBootEnabled && ukiEnabled) ''."org.nixos.systemd-boot".uki = $uki''
  );

  # Build the system closure
  systemBuilder = ''
    set -e
    mkdir -p $out

    # Copy and configure the init script (stage-2)
    cp ${config.system.build.bootStage2} $out/init
    chmod +x $out/init

    # Substitute system configuration path
    substituteInPlace $out/init \
      --subst-var-by systemConfig $out

    # Copy activation script
    cp ${config.system.build.activationScript} $out/activate
    chmod +x $out/activate

    # Substitute @out@ in activation script
    substituteInPlace $out/activate \
      --replace '@out@' "$out"

    # Create bin directory and switch-to-configuration wrapper
    mkdir -p $out/bin
    cat > $out/bin/switch-to-configuration <<'WRAPPER'
    #!${pkgs.runtimeShell}
    set -e
    action="''${1:-switch}"

    # Install bootloader when requested (e.g. during disk image creation)
    if [ -n "$EKAOS_INSTALL_BOOTLOADER" ] || [ -n "$NIXOS_INSTALL_BOOTLOADER" ]; then
      if [ -x $out/bin/install-bootloader ]; then
        echo "Installing bootloader..."
        $out/bin/install-bootloader $out
      fi

      # Write boot entry directly (fallback for fresh installs without generations)
      bootMount="${config.boot.loader.efi.efiSysMountPoint}"
      if [ -d "$bootMount" ] && [ ! -f "$bootMount/loader/entries/ekaos.conf" ]; then
        echo "Writing boot entry..."
        mkdir -p "$bootMount/ekaos" "$bootMount/loader/entries"

        # Copy kernel
        cp $out/extra-dependencies/kernel/${config.system.boot.loader.kernelFile} "$bootMount/ekaos/vmlinuz" 2>/dev/null || true

        cp $out/initrd "$bootMount/ekaos/initrd"

        # Write loader config
        cat > "$bootMount/loader/loader.conf" << 'LOADEREOF'
    timeout 3
    default ekaos.conf
    editor no
    LOADEREOF

        # Write boot entry
        cat > "$bootMount/loader/entries/ekaos.conf" << ENTRYEOF
    title   ekaos
    linux   /ekaos/vmlinuz
    initrd  /ekaos/initrd
    options init=$out/init ${toString config.boot.kernelParams}
    ENTRYEOF
      fi
    fi

    exec $out/activate "$action"
    WRAPPER
    chmod +x $out/bin/switch-to-configuration

    # Substitute $out in switch-to-configuration
    substituteInPlace $out/bin/switch-to-configuration \
      --replace '$out' "$out"

    # Create symlinks to key components
    ln -s ${config.system.build.etc}/etc $out/etc
    ln -s ${config.system.path} $out/sw
    ln -s ${config.systemd.package} $out/systemd

    # Bootloader installer; always present so the switch engine can call it
    # unconditionally (it warns when no bootloader is configured).
    ln -s ${config.system.build.installBootLoader} $out/bin/install-bootloader

    # Version of the toplevel layout and unit keys the switch engine reads
    # (see ekaos/lib/systemd-switch-keys.nix). Bump on incompatible changes.
    echo -n "${toString switchContractVersion}" > $out/ekaos-switch-version

    # Write version information
    echo -n "${config.system.ekaos.version}" > $out/ekaos-version

    # Embed package manifest for SBOM generation
    cp ${config.system.build.packageManifest} $out/package-manifest.json
    echo -n "systemd ${toString config.systemd.package.interfaceVersion}" > $out/init-interface-version
    echo -n "${pkgs.stdenv.hostPlatform.system}" > $out/system

    ln -s ${initrdFile} $out/initrd

    # Build UKI if requested
    ${optionalString ukiEnabled ''
            echo "Building Unified Kernel Image (UKI)..."

            # Determine the EFI stub path
            stubName="linux${pkgs.stdenv.hostPlatform.efiArch}.efi.stub"
            stub="${config.systemd.package}/lib/systemd/boot/efi/$stubName"

            if [ ! -f "$stub" ]; then
              echo "error: EFI stub not found at $stub" >&2
              echo "hint: systemd must be built with withBootloader=true and withEfi=true" >&2
              exit 1
            fi

            # Write kernel command line
            echo -n "init=$out/init ${concatStringsSep " " config.boot.kernelParams}" > cmdline.txt

            # Write os-release for the UKI .osrel section
            cat > uki-os-release.txt <<OSREL
      NAME=ekaos
      ID=ekaos
      VERSION=${config.system.ekaos.version}
      VERSION_ID=${config.system.ekaos.version}
      PRETTY_NAME=ekaos ${config.system.ekaos.version} (${config.system.ekaos.label})
      OSREL

            # Calculate VMA offsets from the stub's existing sections
            # Each new section must be placed at a non-overlapping, page-aligned VMA
            highest_end=$(objdump -h "$stub" | awk '
              /^[[:space:]]+[0-9]+/ {
                vma = strtonum("0x" $4)
                size = strtonum("0x" $3)
                end = vma + size
                if (end > max) max = end
              }
              END { printf "%d", max }
            ')

            align=4096

            # .osrel section
            vma_osrel=$(( (highest_end + align - 1) / align * align ))
            osrel_size=$(stat -c%s uki-os-release.txt)

            # .cmdline section
            vma_cmdline=$(( (vma_osrel + osrel_size + align - 1) / align * align ))
            cmdline_size=$(stat -c%s cmdline.txt)

            # .linux section
            vma_linux=$(( (vma_cmdline + cmdline_size + align - 1) / align * align ))
            kernelFile="${config.boot.kernelPackages.kernel}/${config.system.boot.loader.kernelFile}"
            linux_size=$(stat -c%s "$kernelFile")

            # .initrd section
            vma_initrd=$(( (vma_linux + linux_size + align - 1) / align * align ))

            objcopy \
              --add-section .osrel=uki-os-release.txt --set-section-flags .osrel=readonly,data \
              --change-section-vma .osrel=$vma_osrel \
              --add-section .cmdline=cmdline.txt --set-section-flags .cmdline=readonly,data \
              --change-section-vma .cmdline=$vma_cmdline \
              --add-section .linux="$kernelFile" --set-section-flags .linux=readonly,data \
              --change-section-vma .linux=$vma_linux \
              --add-section .initrd=${initrdFile} --set-section-flags .initrd=readonly,data \
              --change-section-vma .initrd=$vma_initrd \
              "$stub" \
              $out/uki.efi

            echo "UKI built: $out/uki.efi"
    ''}

    # Generate bootspec (boot.json)
    ${pkgs.jq}/bin/jq \
      --arg toplevel "$out" --arg init "$out/init" --arg uki "$out/uki.efi" \
      '${bootspecFilter}' < ${bootspecJson} > $out/boot.json

    # kmod and udev look for modules under /run/booted-system/kernel-modules
    # (and /run/current-system/kernel-modules); /lib/modules does not exist.
    ln -s ${config.system.modulesTree} $out/kernel-modules

    # Create extra dependencies file for GC roots
    mkdir -p $out/extra-dependencies
    ln -s ${config.boot.kernelPackages.kernel} $out/extra-dependencies/kernel
    ln -s ${config.system.build.initrd} $out/extra-dependencies/initrd
  '';

  # The top-level system derivation
  baseSystem = pkgs.stdenvNoCC.mkDerivation {
    name = "ekaos-system-${config.system.ekaos.label}";
    preferLocalBuild = true;
    allowSubstitutes = false;

    buildCommand = systemBuilder;

    nativeBuildInputs = lib.optionals ukiEnabled [
      pkgs.binutils
      pkgs.gawk
    ];

    # Pass through for use in scripts
    inherit (pkgs) jq;
    inherit (config.systemd) package;
  };

  # Helper function to create service manager variants
  # Each variant uses extendModules to enable a specific service manager
  mkServiceManagerVariant =
    name:
    (extendModules {
      modules = [
        {
          # Enable only the selected service manager, disable all others
          serviceManager.systemd.enable = mkForce (name == "systemd");
          serviceManager.runit.enable = mkForce (name == "runit");
          serviceManager.launchd.enable = mkForce (name == "launchd");
          serviceManager.rcd.enable = mkForce (name == "rcd");
        }
      ];
    }).config.system.build.toplevel;

in

{
  options = {
    system.ekaos.version = mkOption {
      type = types.str;
      default = "24.11";
      description = "The ekaos version string.";
    };

    system.ekaos.label = mkOption {
      type = types.str;
      default = "ekaos";
      description = "Label for the system (shown in boot menu).";
    };

    system.stateVersion = mkOption {
      type = types.str;
      default = config.system.ekaos.version;
      defaultText = literalExpression "config.system.ekaos.version";
      description = ''
        The version of ekaos at the time of initial installation. This is
        used by modules to avoid breaking changes on existing deployments.
        Do not change this after installation.
      '';
    };

    # Top-level systemd options for backward compatibility
    # These are set by service-managers/systemd.nix when systemd is enabled
    systemd.package = mkOption {
      type = types.package;
      default = pkgs.systemd;
      description = "The systemd package to use.";
    };

    systemd.defaultTarget = mkOption {
      type = types.str;
      default = "multi-user.target";
      description = "The default systemd target to boot into.";
    };

    system.build.installBootLoader = mkOption {
      type = types.package;
      internal = true;
      default = pkgs.writeShellScript "no-bootloader" ''
        echo "warning: no bootloader is configured; this generation will not be added to the boot menu" >&2
      '';
      defaultText = literalExpression "a script that only prints a warning";
      description = ''
        Script that installs the bootloader for a toplevel, called as
        `install-bootloader <toplevel>`. Bootloader modules set it.
      '';
    };

    system.build.toplevel = mkOption {
      type = types.package;
      description = ''
        The complete system closure.

        This derivation contains everything needed to boot and run
        the system: init script, activation script, /etc, packages, etc.
      '';
    };

    system.build.nixos-install = mkOption {
      type = types.package;
      default = pkgs.nixos-install;
      description = "The nixos-install tool for installing the system.";
    };

    system.build.nixos-enter = mkOption {
      type = types.package;
      default = pkgs.nixos-enter;
      description = "The nixos-enter tool for entering a NixOS chroot.";
    };

    system.build.systemd = mkOption {
      type = types.package;
      description = ''
        Complete system closure with systemd service manager.

        This variant uses systemd for service management.
        Build with: nix-build -A config.system.build.systemd
      '';
    };

    system.build.runit = mkOption {
      type = types.package;
      description = ''
        Complete system closure with runit service manager.

        This variant uses runit for service management.
        Build with: nix-build -A config.system.build.runit
      '';
    };

    system.build.launchd = mkOption {
      type = types.package;
      description = ''
        Complete system closure with launchd service manager (stub).

        Note: This is a stub for architecture completeness.
        launchd is macOS-specific and cannot run as PID 1 on Linux.
      '';
    };

    system.build.rcd = mkOption {
      type = types.package;
      description = ''
        Complete system closure with BSD rc.d service manager (stub).

        Note: This is a stub for architecture completeness.
        rc.d requires BSD kernel and userland.
      '';
    };

    system.path = mkOption {
      type = types.package;
      description = ''
        The system environment (/run/current-system/sw).

        Contains all packages that should be available system-wide.
      '';
    };

    system.extraDependencies = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = ''
        Extra build-time dependencies for the system.
        These packages will be referenced by the system derivation to ensure
        they're built and available at build time.
      '';
    };

    environment.packages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = ''
        Context-agnostic package list. In the system context these are
        forwarded to environment.systemPackages. Language modules and
        devshells write to this option instead of systemPackages directly.
      '';
    };

    environment.systemPackages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Packages to install in the system environment.";
      example = literalExpression "[ pkgs.vim pkgs.git ]";
    };

    environment.defaultPackages = mkOption {
      type = types.listOf types.package;
      default = with pkgs; [
        coreutils
        util-linux
        systemd
        bash
        gnugrep
        sed
        gawk
        findutils
        diffutils
        gnutar
        gzip
        xz
        zstd
        less
        procps-ng
        iproute2
        iputils
        netcat
        curl
        which
        getent
      ];
      defaultText = literalExpression "[ pkgs.coreutils pkgs.util-linux ... ]";
      description = ''
        Set of default packages for a functional system. These can be
        removed for a more minimal installation.
      '';
    };

    environment.pathsToLink = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = ''
        Directories to be symlinked in /run/current-system/sw, in addition
        to /bin, /sbin, /lib, /share and /etc.
      '';
    };
  };

  config = {
    # Default system build (uses systemd by default via misc/defaults.nix)
    system.build.toplevel = baseSystem;

    # Service manager variants - lazily evaluated via extendModules
    # Users select the service manager by choosing which build attribute to use
    system.build.systemd = mkServiceManagerVariant "systemd";
    system.build.runit = mkServiceManagerVariant "runit";
    system.build.launchd = mkServiceManagerVariant "launchd";
    system.build.rcd = mkServiceManagerVariant "rcd";

    # Defined here rather than as the option default, so that modules
    # adding directories don't drop these
    environment.pathsToLink = [
      "/bin"
      "/sbin"
      "/lib"
      "/share"
      "/etc"
    ];

    # Build system path from packages
    system.path = pkgs.buildEnv {
      name = "system-path";
      paths = config.environment.systemPackages;
      inherit (config.environment) pathsToLink;
      ignoreCollisions = true;
    };

    # Include default packages and language module packages in system environment
    environment.systemPackages = config.environment.defaultPackages ++ config.environment.packages;
  };
}
