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

  # Socket activation. A service opts in with
  #   services.<name>.systemd.socket = {
  #     listenStreams = [ "/run/foo.sock" ];   # ListenStream= entries
  #     socketConfig = { SocketMode = "0660"; };  # extra [Socket] keys
  #     unitConfig = { };                       # extra [Unit] keys
  #     wantedBy = [ "sockets.target" ];        # default
  #   };
  # which generates <name>.socket; the service then Requires= and is
  # After= that socket.
  socketOf = serviceCfg: (serviceCfg.systemd or { }).socket or null;
  socketWantedBy = serviceCfg: (socketOf serviceCfg).wantedBy or [ "sockets.target" ];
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

      # Dependencies (a socket-activated service depends on its socket)
      socketDeps = optional (socketOf serviceCfg != null) "${name}.socket";
      after = (systemdCfg.after or [ ]) ++ socketDeps;
      wants = systemdCfg.wants or [ ];
      requires = (systemdCfg.requires or [ ]) ++ socketDeps;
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
        ${unitKeyLines (removeAttrs serviceConfig [ "Type" ])}

        [Install]
        ${concatMapStringsSep "\n" (t: "WantedBy=${t}") wantedBy}
      '';
    };

  # Generate all systemd units
  systemdUnits = mapAttrs mkSystemdUnit enabledServices;

  # Generate a socket unit for a socket-activated service
  mkSystemdSocket =
    name: serviceCfg:
    let
      sock = socketOf serviceCfg;
    in
    pkgs.writeTextFile {
      name = "${name}.socket";
      text = ''
        [Unit]
        Description=${sock.description or "${serviceCfg.description or name} socket"}
        ${unitKeyLines (sock.unitConfig or { })}

        [Socket]
        ${concatMapStringsSep "\n" (l: "ListenStream=${l}") (sock.listenStreams or [ ])}
        ${unitKeyLines (sock.socketConfig or { })}

        [Install]
        ${concatMapStringsSep "\n" (t: "WantedBy=${t}") (socketWantedBy serviceCfg)}
      '';
    };

  socketUnits = mapAttrs mkSystemdSocket (
    filterAttrs (_: serviceCfg: socketOf serviceCfg != null) enabledServices
  );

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
        ${unitKeyLines (removeAttrs serviceConfig [ "Type" ])}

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
      default = config.boot.kernelPackages.systemd;
      defaultText = literalExpression "config.boot.kernelPackages.systemd";
      description = "The systemd package to use. systemd is built against the kernel, so it comes from the kernel package set.";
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
      systemd.install.system =
        mapAttrs' (
          name: serviceCfg: nameValuePair "${name}.service" { wantedBy = systemWantedBy serviceCfg; }
        ) enabledServices
        // mapAttrs' (
          name: _: nameValuePair "${name}.socket" { wantedBy = socketWantedBy enabledServices.${name}; }
        ) socketUnits;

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

        # Copy socket units of socket-activated services
        (mapAttrs' (
          name: unit: nameValuePair "systemd/system/${name}.socket" { source = unit; }
        ) socketUnits)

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
        #
        # Services with ConditionXxx= that make them skip gracefully when not
        # applicable (pcrlock, tpm2, pstore, sysext, oomd, boot-update, etc.)
        # are left to the upstream preset — they simply won't run when their
        # conditions aren't met.
        #
        # Services that need dedicated system users (resolved, networkd,
        # timesyncd, oomd) are disabled here; the corresponding ekaos service
        # modules create the users and enable the services when configured.
        {
          "systemd/system-preset/00-ekaos.preset".text = ''
            # Interactive first-boot wizard — hangs in unattended environments.
            # ekaos pre-generates /etc/machine-id so ConditionFirstBoot=yes is
            # never true, but disable explicitly as a safety net.
            disable systemd-firstboot.service

            # These daemons run as dedicated users (systemd-resolve,
            # systemd-network, systemd-timesync, systemd-oom) that must be
            # created before the service starts.  The ekaos service modules
            # (services.resolved, services.timesyncd, networking, etc.) handle
            # user creation and re-enable the units when opted in.
            disable systemd-resolved.service
            disable systemd-networkd.service
            disable systemd-networkd-wait-online.service
            disable systemd-timesyncd.service
            disable systemd-oomd.service
            disable systemd-oomd.socket

            # homed manages encrypted home directories — opt-in feature that
            # requires explicit configuration.
            disable systemd-homed.service
            disable systemd-homed-activate.service
          '';
        }

        # Install essential systemd targets and units from the systemd package.
        # Units live under example/ in the package (moved from lib/ during build).
        (
          let
            sysDir = "${cfg.package}/example/systemd/system";
            targets = [
              # Boot chain: sysinit → basic → multi-user
              "sysinit.target"
              "basic.target"
              "multi-user.target"
              # Filesystem targets
              "local-fs.target"
              "local-fs-pre.target"
              "remote-fs.target"
              "remote-fs-pre.target"
              "swap.target"
              # Service targets
              "sockets.target"
              "timers.target"
              "paths.target"
              "slices.target"
              "network.target"
              "network-online.target"
              "network-pre.target"
              # Recovery / power
              "rescue.target"
              "emergency.target"
              "shutdown.target"
              "halt.target"
              "poweroff.target"
              "reboot.target"
              # Getty
              "getty.target"
              "getty-pre.target"
            ];
          in
          lib.listToAttrs (
            map (t: lib.nameValuePair "systemd/system/${t}" { source = "${sysDir}/${t}"; }) targets
          )
          // {
            "systemd/system/default.target".source = "${sysDir}/${cfg.defaultTarget}";
          }
        )
      ];

      # Make all packaged systemd units discoverable at runtime.
      # The systemd package moves units from lib/ to example/ during build;
      # adding example/systemd/system to the search path lets systemd find
      # services, sockets, and other units it ships (journald, udevd, etc.).
      boot.extraSystemdUnitPaths = [ "${cfg.package}/example/systemd/system" ];

      # Expose systemd options for backward compatibility
      systemd.package = cfg.package;
      systemd.defaultTarget = cfg.defaultTarget;
    }
  ]);
}
