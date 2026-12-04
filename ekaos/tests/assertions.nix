# Assertion and warning enforcement tests (pure eval, no VM)
# Validates that a failed entry in `assertions` makes
# system.build.toplevel (and its service manager variants) throw, and
# that a configuration whose assertions hold, or which only has
# warnings, still evaluates.
#
# Usage:
#   nix-build ekaos/tests/assertions.nix
#   cat result/test-results.txt
{
  pkgs ? import ../../. { },
}:

let
  inherit (pkgs) lib;

  evalEkaos =
    modules:
    (import ../eval-config.nix { inherit lib pkgs; }) {
      modules = [
        {
          serviceManager.systemd.enable = lib.mkDefault true;
          fileSystems."/" = {
            device = "/dev/null";
            fsType = "ext4";
          };
        }
      ]
      ++ modules;
    };

  failing = evalEkaos [
    {
      assertions = [
        {
          assertion = false;
          message = "ekaos assertions test: this assertion always fails";
        }
      ];
    }
  ];

  passing = evalEkaos [
    {
      assertions = [
        {
          assertion = true;
          message = "ekaos assertions test: this assertion always holds";
        }
      ];
    }
  ];

  warning = evalEkaos [
    {
      warnings = [ "ekaos assertions test: this warning is expected" ];
    }
  ];

  evaluates = drv: (builtins.tryEval drv.drvPath).success;

  checks = {
    "failed assertion stops toplevel" = !evaluates failing.config.system.build.toplevel;
    "failed assertion stops runit variant" = !evaluates failing.config.system.build.runit;
    "passing assertion evaluates toplevel" = evaluates passing.config.system.build.toplevel;
    "warning alone evaluates toplevel" = evaluates warning.config.system.build.toplevel;
  };

  failures = lib.attrNames (lib.filterAttrs (_: ok: !ok) checks);
in

assert lib.assertMsg (failures == [ ]) (
  "ekaos assertions tests failed:\n" + lib.concatMapStringsSep "\n" (n: "- ${n}") failures
);

pkgs.runCommand "ekaos-assertions-tests" { } ''
  mkdir -p $out
  cat > $out/test-results.txt <<'RESULTS'
  ${lib.concatStringsSep "\n" (lib.mapAttrsToList (n: _: "PASS: ${n}") checks)}
  RESULTS
  cat $out/test-results.txt
  touch $out/success
''
