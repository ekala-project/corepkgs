# do-agent — DigitalOcean droplet metrics agent
# Sends resource usage to DigitalOcean for the droplet's graphs and alerts.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.services.do-agent;

in

{
  options = {
    services.do-agent = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether to enable do-agent, the DigitalOcean droplet metrics
          agent. It only works on a DigitalOcean droplet.
        '';
      };

      package = mkOption {
        type = types.package;
        default = pkgs.do-agent;
        defaultText = literalExpression "pkgs.do-agent";
        description = "The do-agent package to use.";
      };

      description = mkOption {
        type = types.str;
        default = "The DigitalOcean Monitoring Agent";
        description = "Service description.";
      };

      command = mkOption {
        type = types.str;
        internal = true;
        description = "Command to run (set automatically).";
      };

      args = mkOption {
        type = types.listOf types.str;
        internal = true;
        default = [ ];
        description = "Command arguments (set automatically).";
      };

      user = mkOption {
        type = types.str;
        default = "do-agent";
        description = ''
          User to run the agent as. It is a systemd DynamicUser, so it
          needs no entry in users.users.
        '';
      };

      restartPolicy = mkOption {
        type = types.str;
        default = "always";
        description = "Restart policy.";
      };

      extraArgs = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "--no-collector.arp.netlink" ];
        description = "Extra command-line arguments for do-agent.";
      };

      systemd = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        description = "Systemd-specific options.";
      };
    };
  };

  config = mkIf cfg.enable {
    services.do-agent = {
      command = getExe cfg.package;
      args = [ "--syslog" ] ++ cfg.extraArgs;

      # Mirrors upstream's packaging/etc/systemd/system/do-agent.service.
      systemd = {
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          DynamicUser = true;
          OOMScoreAdjust = -900;
          SyslogIdentifier = "DigitalOceanAgent";
          PrivateTmp = true;
          ProtectSystem = "full";
          ProtectHome = true;
          NoNewPrivileges = true;
        };
      };
    };
  };
}
