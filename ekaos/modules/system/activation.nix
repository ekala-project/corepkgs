# System activation script framework
# Builds and manages activation scripts that configure the system
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  etcWithMode = filter (f: f.enable && f.mode != null) (attrValues config.environment.etc);

  # Activation script type
  activationScriptType = types.submodule {
    options = {
      deps = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "List of activation scripts this one depends on.";
      };

      text = mkOption {
        type = types.lines;
        description = "Shell script content for this activation script.";
      };

      supportsDryActivation = mkOption {
        type = types.bool;
        default = false;
        description = "Whether this script supports dry activation (testing mode).";
      };
    };
  };

  activationLib = import ../../lib/activation-script.nix { inherit lib pkgs; };

  # Reconciles /etc/systemd/{system,user} against /etc/static
  pruneEtc = pkgs.writeShellScript "ekaos-prune-etc" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.findutils
        pkgs.diffutils
      ]
    }
    ${builtins.readFile ./prune-etc.sh}
  '';

  syncUnitDir = pkgs.writeShellScript "ekaos-sync-unit-dir" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.findutils
      ]
    }
    ${builtins.readFile ./sync-unit-dir.sh}
  '';

  # Tools the snippets call by bare name. The system profile comes last
  # so that boot (stage-2 PATH) and switch (sudo secure_path) see the same
  # tools.
  activationPath = [
    pkgs.coreutils
    pkgs.findutils
    pkgs.grep
    pkgs.sed
    pkgs.gawk
    pkgs.getent
    pkgs.shadow
    pkgs.util-linux
    pkgs.kmod
    pkgs.net-tools
    pkgs.procps
    config.systemd.package
    config.system.path
  ];

  activationScript = activationLib.mkActivationScript {
    scripts = config.system.activationScripts;
    path = activationPath;
  };

in

{
  options = {
    system.activationScripts = mkOption {
      type = types.attrsOf activationScriptType;
      default = { };
      description = ''
        Activation scripts that configure the system.

        These scripts run during system activation (boot and switch).
        They should be idempotent and handle being run multiple times.

        Scripts are run in dependency order based on the 'deps' field.
      '';
      example = literalExpression ''
        {
          myScript = {
            deps = [ "etc" ];
            text = '''
              echo "Setting up my component"
              mkdir -p /var/lib/myservice
            ''';
          };
        }
      '';
    };

    system.build.activationScript = mkOption {
      type = types.package;
      internal = true;
      description = "The system activation script.";
    };
  };

  config = {
    system.build.activationScript = activationScript;

    # Core activation scripts
    system.activationScripts = {
      # Set up /etc
      etc = {
        deps = [ ];
        text = ''
          echo "Setting up /etc..."
          mkdir -p /etc

          # Remember the previous generation's tree so files it installed
          # and this one dropped can be pruned below.
          oldEtcStatic=
          if [ -L /etc/static ]; then
            oldEtcStatic=$(readlink -f /etc/static)
          fi
          ln -sfn ${config.system.build.etc}/etc /etc/.static.tmp
          mv -T /etc/.static.tmp /etc/static

          # Copy one entry of /etc/static into a directory under /etc.
          # cp cannot replace a directory with a file or the other way
          # round, so an entry that changed type is removed first, but only
          # if the previous generation installed it; anything else is left
          # for the administrator.
          etcFailed=
          installEtcEntry() {
            local src=$1 destDir=$2 rel=$3
            local dest="$destDir/''${src##*/}"
            if [ -e "$dest" ] || [ -L "$dest" ]; then
              local srcIsDir="" destIsDir=""
              if [ -d "$src" ]; then srcIsDir=1; fi
              if [ -d "$dest" ]; then destIsDir=1; fi
              if [ "$srcIsDir" != "$destIsDir" ]; then
                if [ -n "$oldEtcStatic" ] \
                  && { [ -e "$oldEtcStatic/$rel" ] || [ -L "$oldEtcStatic/$rel" ]; }; then
                  rm -rf "$dest"
                else
                  echo "Not replacing $dest: its type changed and the previous generation did not install it" >&2
                  etcFailed=1
                  return 0
                fi
              fi
            fi
            cp -rfL "$src" "$destDir/"
          }

          # Copy files from /etc/static to /etc, overwriting any existing files.
          # The systemd unit directories are excluded: they are reconciled
          # below so that administrator state survives activation.
          for entry in /etc/static/*; do
            [ -e "$entry" ] || continue
            name=''${entry##*/}
            if [ "$name" = systemd ] && [ -d "$entry" ]; then
              mkdir -p /etc/systemd
              for sub in "$entry"/*; do
                case "''${sub##*/}" in
                  system | user) continue ;;
                esac
                installEtcEntry "$sub" /etc/systemd "systemd/''${sub##*/}"
              done
            else
              installEtcEntry "$entry" /etc "$name"
            fi
          done

          # Copies keep the read-only store mode; apply the declared ones
          ${concatMapStrings (f: ''
            chmod ${f.mode} /etc/${escapeShellArg f.target}
          '') etcWithMode}

          # Remove files the previous generation installed and this one no
          # longer provides (administrator changes are kept).
          if [ -n "$oldEtcStatic" ]; then
            ${pruneEtc} "$oldEtcStatic" /etc/static /etc
          fi

          # Staging directories from the old imperative package-unit linking
          rm -rf /etc/systemd/system-packages /etc/systemd/user-packages

          # Reconcile the unit directories: links into /etc/static are
          # managed by the configuration, everything else is left alone.
          ${syncUnitDir} /etc/static/systemd/system /etc/systemd/system
          ${syncUnitDir} /etc/static/systemd/user /etc/systemd/user

          if [ -n "$etcFailed" ]; then
            echo "Some /etc entries could not be installed" >&2
            exit 1
          fi
        '';
        supportsDryActivation = true;
      };

      # Set up systemd
      systemd = {
        deps = [ "etc" ];
        text = ''
          echo "Setting up systemd units..."

          # Ensure machine-id exists so systemd does not enter first-boot mode
          # (first-boot mode runs systemd-firstboot which prompts interactively)
          if [ ! -s /etc/machine-id ]; then
            ${config.systemd.package}/bin/systemd-machine-id-setup 2>/dev/null \
              || head -c 16 /dev/urandom | od -A n -t x1 | tr -d ' \n' > /etc/machine-id
          fi

          # Reload systemd if it's running
          if [ -e /run/systemd/system ]; then
            systemctl daemon-reload || true

            # Reload user service managers for all logged-in users
            for uid in $(loginctl list-users --no-legend 2>/dev/null | awk '{print $1}'); do
              systemctl --user -M "$uid@" daemon-reload 2>/dev/null || true
            done
          fi
        '';
        supportsDryActivation = false;
      };
    };
  };
}
