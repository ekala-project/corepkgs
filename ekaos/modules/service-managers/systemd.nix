# Systemd service manager for ekaos
# Consumes services.* definitions and generates systemd unit files
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  unitPath = import ../../lib/unit-path.nix {
    inherit lib pkgs;
    systemd = config.systemd.package;
  };

  # Render free-form unit keys; lists repeat the key, as systemd allows
  unitKeyLines =
    attrs:
    concatStringsSep "\n" (
      flatten (
        mapAttrsToList (
          k: v: map (x: "${k}=${if isBool x then (if x then "yes" else "no") else toString x}") (toList v)
        ) attrs
      )
    );

  cfg = config.serviceManager.systemd;

  # Upstream units disabled by the 00-ekaos.preset policy, which are also
  # kept out of the upstream .wants/ links installed with systemd.
  presetDisabledUnits = [
    # Interactive first-boot wizard — hangs in unattended environments.
    # ekaos pre-generates /etc/machine-id so ConditionFirstBoot=yes is
    # never true, but disable explicitly as a safety net.
    "systemd-firstboot.service"

    # These daemons run as dedicated users (systemd-resolve,
    # systemd-network, systemd-timesync, systemd-oom) that must be
    # created before the service starts.  The ekaos service modules
    # (services.resolved, services.timesyncd, networking, etc.) handle
    # user creation and enable the units when opted in.
    "systemd-resolved.service"
    "systemd-networkd.service"
    "systemd-networkd-wait-online.service"
    "systemd-timesyncd.service"
    "systemd-oomd.service"
    "systemd-oomd.socket"

    # homed manages encrypted home directories — opt-in feature that
    # requires explicit configuration.
    "systemd-homed.service"
    "systemd-homed-activate.service"
  ];

  # Shell case pattern matching presetDisabledUnits
  disabledPattern = concatMapStringsSep " | " escapeShellArg presetDisabledUnits;

  # Filter to only include enabled services with command set
  enabledServices = filterAttrs (
    name: service: (service.enable or false) == true && (service.command or null) != null
  ) config.services;

  # Filter to only include enabled user services with command set
  enabledUserServices = filterAttrs (
    name: service: service.enable == true && service.command != null
  ) config.users.services;

  # Switch-engine keys (X-RestartIfChanged, ...). Services pass them through
  # their untyped `systemd` attrset, e.g. services.foo.systemd.stopIfChanged.
  switchKeys = import ../../lib/systemd-switch-keys.nix { inherit lib pkgs; };

  # Targets that pull in a generated unit. Shared by the [Install] section and
  # the declarative enablement links so the two cannot drift apart.
  systemWantedBy = serviceCfg: (serviceCfg.systemd or { }).wantedBy or [ "multi-user.target" ];
  userWantedBy = serviceCfg: (serviceCfg.systemd or { }).wantedBy or [ "default.target" ];

  # Generate a systemd unit file for a service
  mkSystemdUnit =
    name: serviceCfg:
    let
      # Map restartPolicy to systemd Restart directive
      restartValue =
        {
          always = "always";
          on-failure = "on-failure";
          never = "no";
        }
        .${serviceCfg.restartPolicy or "always"} or "always";

      # Build command with args
      execStart =
        if (serviceCfg.args or [ ]) == [ ] then
          serviceCfg.command
        else
          "${serviceCfg.command} ${concatStringsSep " " serviceCfg.args}";

      # Environment variables
      envVars = mapAttrsToList (k: v: "Environment=\"${k}=${v}\"") (serviceCfg.environment or { });
      pathLine = unitPath.environmentLine {
        packages = serviceCfg.path or [ ];
        environment = serviceCfg.environment or { };
      };

      # Systemd-specific options
      systemdCfg = serviceCfg.systemd or { };

      # Dependencies
      after = systemdCfg.after or [ ];
      wants = systemdCfg.wants or [ ];
      requires = systemdCfg.requires or [ ];
      before = systemdCfg.before or [ ];
      wantedBy = systemWantedBy serviceCfg;

      # Service config overrides
      serviceConfig = systemdCfg.serviceConfig or { };
      unitConfig = systemdCfg.unitConfig or { };

    in
    pkgs.writeTextFile {
      name = "${name}.service";
      text = ''
        [Unit]
        Description=${serviceCfg.description or name}
        ${concatMapStringsSep "\n" (d: "After=${d}") after}
        ${concatMapStringsSep "\n" (d: "Wants=${d}") wants}
        ${concatMapStringsSep "\n" (d: "Requires=${d}") requires}
        ${concatMapStringsSep "\n" (d: "Before=${d}") before}
        ${unitKeyLines unitConfig}
        ${switchKeys.unitLines name systemdCfg}

        [Service]
        ${switchKeys.serviceLines systemdCfg}
        Type=${serviceConfig.Type or "simple"}
        ExecStart=${execStart}
        ${optionalString (
          (serviceCfg.preStart or "") != ""
        ) "ExecStartPre=${pkgs.writeShellScript "${name}-prestart" serviceCfg.preStart}"}
        ${optionalString (
          (serviceCfg.postStart or "") != ""
        ) "ExecStartPost=${pkgs.writeShellScript "${name}-poststart" serviceCfg.postStart}"}
        ${optionalString (
          (serviceCfg.postStop or "") != ""
        ) "ExecStopPost=${pkgs.writeShellScript "${name}-poststop" serviceCfg.postStop}"}
        Restart=${restartValue}
        ${optionalString (serviceCfg.user or null != null) "User=${serviceCfg.user}"}
        ${optionalString (serviceCfg.group or null != null) "Group=${serviceCfg.group}"}
        ${optionalString (
          serviceCfg.workingDirectory or null != null
        ) "WorkingDirectory=${serviceCfg.workingDirectory}"}
        ${concatStringsSep "\n" envVars}
        ${pathLine}
        ${concatStringsSep "\n" (mapAttrsToList (k: v: "${k}=${toString v}") serviceConfig)}

        [Install]
        ${concatMapStringsSep "\n" (t: "WantedBy=${t}") wantedBy}
      '';
    };

  # Generate all systemd units
  systemdUnits = mapAttrs mkSystemdUnit enabledServices;

  # Generate a systemd user unit file for a user service
  mkUserSystemdUnit =
    name: serviceCfg:
    let
      restartValue =
        {
          always = "always";
          on-failure = "on-failure";
          never = "no";
        }
        .${serviceCfg.restartPolicy} or "always";

      execStart =
        if serviceCfg.args == [ ] then
          serviceCfg.command
        else
          "${serviceCfg.command} ${concatStringsSep " " serviceCfg.args}";

      envVars = mapAttrsToList (k: v: "Environment=\"${k}=${v}\"") serviceCfg.environment;
      pathLine = unitPath.environmentLine {
        packages = serviceCfg.path or [ ];
        inherit (serviceCfg) environment;
      };

      systemdCfg = serviceCfg.systemd;

      after = systemdCfg.after or [ ];
      wants = systemdCfg.wants or [ ];
      requires = systemdCfg.requires or [ ];
      before = systemdCfg.before or [ ];
      wantedBy = userWantedBy serviceCfg;

      serviceConfig = systemdCfg.serviceConfig or { };
      unitConfig = systemdCfg.unitConfig or { };

    in
    pkgs.writeTextFile {
      name = "${name}.service";
      text = ''
        [Unit]
        Description=${serviceCfg.description}
        ${concatMapStringsSep "\n" (d: "After=${d}") after}
        ${concatMapStringsSep "\n" (d: "Wants=${d}") wants}
        ${concatMapStringsSep "\n" (d: "Requires=${d}") requires}
        ${concatMapStringsSep "\n" (d: "Before=${d}") before}
        ${unitKeyLines unitConfig}
        ${switchKeys.unitLines name systemdCfg}

        [Service]
        ${switchKeys.serviceLines systemdCfg}
        Type=${serviceConfig.Type or "simple"}
        ExecStart=${execStart}
        ${optionalString (
          serviceCfg.preStart != ""
        ) "ExecStartPre=${pkgs.writeShellScript "${name}-prestart" serviceCfg.preStart}"}
        ${optionalString (
          serviceCfg.postStart != ""
        ) "ExecStartPost=${pkgs.writeShellScript "${name}-poststart" serviceCfg.postStart}"}
        ${optionalString (
          serviceCfg.postStop != ""
        ) "ExecStopPost=${pkgs.writeShellScript "${name}-poststop" serviceCfg.postStop}"}
        Restart=${restartValue}
        ${optionalString (
          serviceCfg.workingDirectory != null
        ) "WorkingDirectory=${serviceCfg.workingDirectory}"}
        ${concatStringsSep "\n" envVars}
        ${pathLine}
        ${concatStringsSep "\n" (mapAttrsToList (k: v: "${k}=${toString v}") serviceConfig)}

        [Install]
        ${concatMapStringsSep "\n" (t: "WantedBy=${t}") wantedBy}
      '';
    };

  # Generate all user systemd units
  userSystemdUnits = mapAttrs mkUserSystemdUnit enabledUserServices;

in

{
  options.serviceManager.systemd = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable systemd as the service manager";
    };

    package = mkOption {
      type = types.package;
      default = pkgs.systemd;
      description = "The systemd package to use.";
    };

    defaultTarget = mkOption {
      type = types.str;
      default = "multi-user.target";
      description = "The default systemd target to boot into.";
    };
  };

  config = mkIf cfg.enable (mkMerge [
    # Mutual exclusion assertions
    {
      assertions = [
        {
          assertion = !(config.serviceManager.runit.enable or false);
          message = "Cannot enable both systemd and runit service managers. Only one service manager can be enabled at a time.";
        }
        {
          assertion = !(config.serviceManager.launchd.enable or false);
          message = "Cannot enable both systemd and launchd service managers. Only one service manager can be enabled at a time.";
        }
        {
          assertion = !(config.serviceManager.rcd.enable or false);
          message = "Cannot enable both systemd and rcd service managers. Only one service manager can be enabled at a time.";
        }
      ];
    }

    # Systemd configuration
    {
      # Enable the generated units declaratively; [Install] alone is inert.
      systemd.install.system = mapAttrs' (
        name: serviceCfg: nameValuePair "${name}.service" { wantedBy = systemWantedBy serviceCfg; }
      ) enabledServices;

      systemd.install.user = mapAttrs' (
        name: serviceCfg: nameValuePair "${name}.service" { wantedBy = userWantedBy serviceCfg; }
      ) enabledUserServices;

      # Add systemd units to /etc
      environment.etc = mkMerge [
        # Copy systemd unit files
        (listToAttrs (
          map (
            name:
            nameValuePair "systemd/system/${name}.service" {
              source = systemdUnits.${name};
            }
          ) (attrNames systemdUnits)
        ))

        # Copy user systemd unit files
        (listToAttrs (
          map (
            name:
            nameValuePair "systemd/user/${name}.service" {
              source = userSystemdUnits.${name};
            }
          ) (attrNames userSystemdUnits)
        ))

        # Default systemd configuration
        {
          "systemd/system.conf".text = ''
            [Manager]
            DefaultTimeoutStartSec=90s
            DefaultTimeoutStopSec=90s
          '';
        }

        # systemd's own tmpfiles.d snippets, which it would otherwise look
        # for under /usr/lib. The set NixOS installs; var.conf provides
        # the /var/run -> /run link.
        (listToAttrs (
          map
            (
              conf:
              nameValuePair "tmpfiles.d/${conf}" {
                source = "${config.systemd.package}/example/tmpfiles.d/${conf}";
              }
            )
            [
              "credstore.conf"
              "home.conf"
              "journal-nocow.conf"
              "portables.conf"
              "provision.conf"
              "static-nodes-permissions.conf"
              "systemd.conf"
              "systemd-nologin.conf"
              "systemd-nspawn.conf"
              "systemd-pstore.conf"
              "systemd-tmp.conf"
              "tmp.conf"
              "var.conf"
              "x11.conf"
            ]
        ))

        # Preset policy for first-boot unit enablement.  The 00- prefix gives
        # this file higher priority than the upstream 90-systemd.preset.
        # The same units are kept out of the upstream .wants/ links below.
        #
        # Services with ConditionXxx= that make them skip gracefully when not
        # applicable (pcrlock, tpm2, pstore, sysext, oomd, boot-update, etc.)
        # are left to the upstream preset — they simply won't run when their
        # conditions aren't met.
        {
          "systemd/system-preset/00-ekaos.preset".text = concatMapStrings (
            unit: "disable ${unit}\n"
          ) presetDisabledUnits;
        }
      ];

      # Link every unit systemd ships (example/systemd/{system,user}) into
      # the generated unit trees, as NixOS does, so the upstream units
      # (journald, udevd, logind, tmpfiles-setup, ...) are part of each
      # generation: the switch engine sees and restarts them, and they follow
      # the generation's systemd instead of a unit path inherited by PID 1.
      #
      # Runs after the generated units, packaged units (systemd.packages) and
      # declarative enablement links, none of which are shadowed. Alias
      # symlinks (autovt@.service, dbus-org.freedesktop.login1.service, ...)
      # stay relative so systemd keeps treating them as aliases.
      environment.etcBuildCommands = mkAfter ''
        # Link an upstream unit directory into a unit tree without shadowing
        # entries already there. .wants/, .requires/ and .d/ directories are
        # merged entry by entry; .wants/ and .requires/ links to units in
        # presetDisabledUnits are skipped.
        ekaosLinkUpstreamUnits() {
          local src=$1 dest=$2 entry name sub subname target
          [ -d "$src" ] || return 0
          mkdir -p "$dest"
          for entry in "$src"/*; do
            [ -e "$entry" ] || [ -L "$entry" ] || continue
            name=''${entry##*/}
            if [ -d "$entry" ] && [ ! -L "$entry" ]; then
              if [ -L "$dest/$name" ] || { [ -e "$dest/$name" ] && [ ! -d "$dest/$name" ]; }; then
                continue
              fi
              mkdir -p "$dest/$name"
              for sub in "$entry"/*; do
                [ -e "$sub" ] || [ -L "$sub" ] || continue
                subname=''${sub##*/}
                case "$name" in
                  *.wants | *.requires)
                    case "$subname" in
                      ${disabledPattern}) continue ;;
                    esac
                    ;;
                esac
                if [ -e "$dest/$name/$subname" ] || [ -L "$dest/$name/$subname" ]; then
                  continue
                fi
                if [ -L "$sub" ]; then
                  # Enablement links (../<unit>) only matter by name
                  ln -s "$(readlink "$sub")" "$dest/$name/$subname"
                else
                  ln -s "$sub" "$dest/$name/$subname"
                fi
              done
            elif [ -e "$dest/$name" ] || [ -L "$dest/$name" ]; then
              continue
            elif [ -L "$entry" ] && target=$(readlink "$entry") && [ "''${target#*/}" = "$target" ]; then
              # Alias to a unit in the same directory
              ln -s "$target" "$dest/$name"
            else
              ln -s "$entry" "$dest/$name"
            fi
          done
        }

        # default.target is an alias, so units wanted by the default target
        # are pulled in under either name.
        if [ ! -e "$out/etc/systemd/system/default.target" ] && [ ! -L "$out/etc/systemd/system/default.target" ]; then
          mkdir -p "$out/etc/systemd/system"
          ln -s ${escapeShellArg cfg.defaultTarget} "$out/etc/systemd/system/default.target"
        fi
        ekaosLinkUpstreamUnits ${escapeShellArg "${cfg.package}/example/systemd/system"} "$out/etc/systemd/system"
        ekaosLinkUpstreamUnits ${escapeShellArg "${cfg.package}/example/systemd/user"} "$out/etc/systemd/user"
      '';

      # Expose systemd options for backward compatibility
      systemd.package = cfg.package;
      systemd.defaultTarget = cfg.defaultTarget;
    }
  ]);
}
