# Rendering of systemd.services / systemd.user.* options into unit files.
# Pure evaluation: the checks compare the text of the generated units.
#
# Usage:
#   nix-build ekaos/tests/systemd-units.nix
#   nix-instantiate --eval --strict -A text ekaos/tests/systemd-units.nix
{
  pkgs ? import ../../. { },
}:

let
  inherit (pkgs) lib;

  config =
    ((import ../eval-config.nix { inherit lib pkgs; }) {
      modules = [
        {
          serviceManager.systemd.enable = true;
          fileSystems."/" = {
            device = "/dev/null";
            fsType = "ext4";
          };

          systemd.services.probe = {
            description = "Probe";
            documentation = [
              "man:probe(8)"
              "https://example.org"
            ];
            after = [ "network.target" ];
            partOf = [ "probe.target" ];
            requisite = [ "local-fs.target" ];
            onFailure = [ "notify@probe.service" ];
            startLimitIntervalSec = 30;
            startLimitBurst = 5;
            wantedBy = [ "multi-user.target" ];
            unitConfig = {
              RequiresMountsFor = "/var/lib/probe";
              ConditionPathExists = [
                "/etc/probe.conf"
                "!/run/probe.disabled"
              ];
              DefaultDependencies = false;
            };
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              SuccessExitStatus = [
                0
                99
              ];
              ExecStart = "/bin/true";
            };
          };

          systemd.timers.probe = {
            unitConfig.ConditionACPower = true;
            timerConfig.OnCalendar = "daily";
          };

          systemd.user.sockets.probe = {
            unitConfig.ConditionUser = "!root";
            listenStreams = [ "%t/probe.sock" ];
          };

          systemd.user.targets.probe = {
            unitConfig.StopWhenUnneeded = true;
          };
        }
      ];
    }).config;

  unitText = path: config.environment.etc.${path}.source.text;

  service = unitText "systemd/system/probe.service";
  timer = unitText "systemd/system/probe.timer";
  socket = unitText "systemd/user/probe.socket";
  target = unitText "systemd/user/probe.target.d/ekaos.conf";

  has = text: line: lib.elem line (lib.splitString "\n" text);

  checks = {
    "service Description" = has service "Description=Probe";
    "service Documentation" = has service "Documentation=man:probe(8) https://example.org";
    "service PartOf" = has service "PartOf=probe.target";
    "service Requisite" = has service "Requisite=local-fs.target";
    "service OnFailure" = has service "OnFailure=notify@probe.service";
    "service StartLimitIntervalSec" = has service "StartLimitIntervalSec=30";
    "service StartLimitBurst" = has service "StartLimitBurst=5";
    "unitConfig string" = has service "RequiresMountsFor=/var/lib/probe";
    "unitConfig list 1" = has service "ConditionPathExists=/etc/probe.conf";
    "unitConfig list 2" = has service "ConditionPathExists=!/run/probe.disabled";
    "unitConfig bool" = has service "DefaultDependencies=no";
    "serviceConfig bool" = has service "RemainAfterExit=yes";
    "serviceConfig list 1" = has service "SuccessExitStatus=0";
    "serviceConfig list 2" = has service "SuccessExitStatus=99";
    "serviceConfig ExecStart" = has service "ExecStart=/bin/true";
    "timer unitConfig" = has timer "ConditionACPower=yes";
    "socket unitConfig" = has socket "ConditionUser=!root";
    "target unitConfig" = has target "StopWhenUnneeded=yes";
  };

  failed = lib.attrNames (lib.filterAttrs (_: ok: !ok) checks);

  text = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: ok: "${if ok then "PASS" else "FAIL"}: ${name}") checks
  );
in
pkgs.runCommand "systemd-units-tests"
  {
    inherit text;
    passthru = {
      inherit
        checks
        failed
        text
        service
        ;
    };
  }
  ''
    mkdir -p $out
    printf '%s\n' "$text" > $out/test-results.txt
    cat $out/test-results.txt
    ${lib.optionalString (failed != [ ]) "exit 1"}
  ''
