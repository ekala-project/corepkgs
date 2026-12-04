# hardware.graphics tests
# Pure evaluation checks that /run/opengl-driver(-32) are wired up via
# tmpfiles, plus an optional layout check of the driver tree that needs
# Mesa to be built or substituted.
#
# Usage:
#   nix-build ekaos/tests/graphics.nix -A eval     # eval only, no Mesa build
#   nix-build ekaos/tests/graphics.nix -A layout   # checks lib/dri etc.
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

  ruleFor = cfg: path: lib.findFirst (r: r.path == path) null cfg.config.tmpfiles.rules;

  tmpfilesConf = cfg: cfg.config.environment.etc."tmpfiles.d/ekaos.conf".text or "";

  failedAssertions = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.config.assertions);

  extraDriver = pkgs.writeTextDir "share/vulkan/icd.d/test_icd.json" "{}";

  disabled = evalEkaos [ { } ];

  basic = evalEkaos [ { hardware.graphics.enable = true; } ];

  with32 = evalEkaos [
    {
      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };
    }
  ];

  extra = evalEkaos [
    {
      hardware.graphics = {
        enable = true;
        extraPackages = [ extraDriver ];
      };
    }
  ];

  basicLink = ruleFor basic "/run/opengl-driver";
  with32Link = ruleFor with32 "/run/opengl-driver-32";
  extraLink = ruleFor extra "/run/opengl-driver";

  checks = {
    "disabled: no /run/opengl-driver rule" = ruleFor disabled "/run/opengl-driver" == null;
    "basic: /run/opengl-driver is a symlink" = basicLink != null && basicLink.type == "symlink";
    "basic: target is the graphics-drivers env" = lib.hasSuffix "-graphics-drivers" basicLink.target;
    "basic: stale /run/opengl-driver-32 is removed" =
      (ruleFor basic "/run/opengl-driver-32").type == "remove";
    "basic: systemd tmpfiles.d has the link" = lib.hasInfix "L /run/opengl-driver " (
      tmpfilesConf basic
    );
    "basic: no failed assertions" = failedAssertions basic == [ ];
    "basic: package defaults to mesa" = basic.config.hardware.graphics.package == pkgs.mesa;
    "with32: /run/opengl-driver-32 is a symlink" = with32Link != null && with32Link.type == "symlink";
    "with32: target is the 32-bit env" = lib.hasSuffix "-graphics-drivers-32bit" with32Link.target;
    "with32: no failed assertions" = failedAssertions with32 == [ ];
    "extra: extraPackages change the driver env" = extraLink.target != basicLink.target;
    "extra: extraPackages not added to systemPackages" =
      !(lib.elem extraDriver extra.config.environment.systemPackages);
  };

  failed = lib.attrNames (lib.filterAttrs (_: ok: !ok) checks);
in
{
  eval =
    assert lib.assertMsg (
      failed == [ ]
    ) "hardware.graphics checks failed: ${lib.concatStringsSep "; " failed}";
    pkgs.writeText "graphics-eval-tests" (
      lib.concatMapStrings (name: "PASS: ${name}\n") (lib.attrNames checks)
    );

  # Builds the driver tree (needs Mesa) and checks the paths that libglvnd,
  # vulkan-loader and GBM search under /run/opengl-driver.
  layout = pkgs.runCommand "graphics-layout-tests" { driverTree = basicLink.target; } ''
    for p in lib/dri lib/gbm share/vulkan/icd.d share/glvnd/egl_vendor.d; do
      if [ ! -e "$driverTree/$p" ]; then
        echo "FAIL: missing $p in $driverTree" >&2
        exit 1
      fi
      echo "PASS: $p" >> $out
    done
  '';
}
