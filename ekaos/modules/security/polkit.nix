# polkit - authorization manager for unprivileged processes talking to
# privileged ones (udisks, NetworkManager, fprintd, systemd, ...)
#
# Follows NixOS's security/polkit.nix. polkitd is D-Bus activated through
# the packaged polkit.service; the package is built to read actions and
# default rules from /run/current-system/sw/share/polkit-1 and local rules
# from /etc/polkit-1/rules.d, and authentication agents run the setuid
# helper from /run/wrappers/bin.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.security.polkit;

  rulesFile = "polkit-1/rules.d/10-ekaos.rules";
in

{
  options.security.polkit = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to enable polkit (PolicyKit) for privilege management.
      '';
    };

    package = mkOption {
      type = types.package;
      default = pkgs.polkit;
      defaultText = literalExpression "pkgs.polkit";
      description = "The polkit package to use.";
    };

    debug = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether polkitd logs debug output (including `polkit.log()` calls
        from rules) to the journal.
      '';
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default =
        if cfg.debug then
          [ "--log-level=debug" ]
        else
          [
            "--no-debug"
            "--log-level=notice"
          ];
      defaultText = literalExpression ''
        if config.security.polkit.debug then [ "--log-level=debug" ]
        else [ "--no-debug" "--log-level=notice" ]
      '';
      description = "Arguments passed to polkitd.";
    };

    extraConfig = mkOption {
      type = types.lines;
      default = "";
      example = ''
        /* Allow any local user to do anything (dangerous!). */
        polkit.addRule(function(action, subject) {
          if (subject.local) return "yes";
        });
      '';
      description = ''
        Extra polkit rules (JavaScript), appended to
        /etc/${rulesFile}. See polkit(8).
      '';
    };

    adminIdentities = mkOption {
      type = types.listOf types.str;
      default = [ "unix-group:wheel" ];
      example = [
        "unix-user:alice"
        "unix-group:admin"
      ];
      description = ''
        Identities that are considered administrators for actions that
        require `auth_admin`.
      '';
    };

    enablePkexecWrapper = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to install pkexec as a setuid wrapper in
        {option}`security.wrapperDir`.
      '';
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package.bin
      cfg.package.out
    ];

    # polkitd talks to its clients over the system bus
    services.dbus.enable = mkDefault true;
    services.dbus.packages = [ cfg.package.out ];

    # polkit.service (D-Bus activated, runs as polkituser)
    systemd.packages = [ cfg.package.out ];

    environment.etc."systemd/system/polkit.service.d/ekaos.conf".text = ''
      [Service]
      ExecStart=
      ExecStart=${
        concatStringsSep " " ([ "${getLib cfg.package}/lib/polkit-1/polkitd" ] ++ cfg.extraArgs)
      }
    '';

    systemd.switchOverrides."polkit.service" = {
      restartTriggers = [ config.system.path ];
      reloadTriggers = [ config.environment.etc.${rulesFile}.text ];
    };

    # Actions and the packaged default rules, read from
    # /run/current-system/sw/share/polkit-1
    environment.pathsToLink = [ "/share/polkit-1" ];

    environment.etc.${rulesFile}.text = ''
      polkit.addAdminRule(function(action, subject) {
        return [${concatMapStringsSep ", " (i: "\"${i}\"") cfg.adminIdentities}];
      });

      ${cfg.extraConfig}
    '';

    security.pam.services.polkit-1 = { };

    # libpolkit-agent-1 runs the helper from the wrapper dir (see the
    # package's postPatch); it must be setuid root to authenticate as
    # another user.
    security.wrappers.polkit-agent-helper-1 = {
      setuid = true;
      owner = "root";
      group = "root";
      source = "${getLib cfg.package}/lib/polkit-1/polkit-agent-helper-1";
    };

    security.wrappers.pkexec = {
      enable = cfg.enablePkexecWrapper;
      setuid = true;
      owner = "root";
      group = "root";
      source = "${cfg.package.bin}/bin/pkexec";
    };

    users.users.polkituser = {
      isSystemUser = true;
      uid = config.ids.uids.polkituser;
      group = "polkituser";
      description = "PolKit daemon";
    };

    users.groups.polkituser.gid = config.ids.gids.polkituser;
  };
}
