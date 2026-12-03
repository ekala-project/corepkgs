# Fingerprint authentication daemon
# Ported from nixpkgs/nixos/modules/services/security/fprintd.nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.fprintd;
  # TODO: tod.enable is broken: there is no pkgs.fprintd-tod, and the
  # FP_TOD_DRIVERS_DIR environment NixOS sets needs a drop-in for the packaged
  # fprintd.service (systemd.services.fprintd would shadow the whole unit).
  fprintdPkg = if cfg.tod.enable then pkgs.fprintd-tod else cfg.package;
in
{
  options.services.fprintd = {
    enable = lib.mkEnableOption "fprintd daemon for fingerprint reader support";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.fprintd or (throw "fprintd package not available");
      defaultText = lib.literalExpression "pkgs.fprintd";
      description = "The fprintd package to use.";
    };

    tod = {
      enable = lib.mkEnableOption "Touch OEM Drivers library support";

      driver = lib.mkOption {
        type = lib.types.package;
        example = lib.literalExpression "pkgs.libfprint-2-tod1-goodix";
        description = "Touch OEM Drivers (TOD) package to use.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    # The D-Bus service file delegates activation to fprintd.service
    # (SystemdService=), so the unit must be installed for pam_fprintd and
    # fprintd-* clients to reach net.reactivated.Fprint.
    services.dbus.packages = [ fprintdPkg ];
    systemd.packages = [ fprintdPkg ];
    environment.systemPackages = [ fprintdPkg ];

    # fprintd authorizes every device method (Claim, Verify, Enroll) through
    # polkit and answers "Not Authorized" when polkitd is unreachable.
    security.polkit.enable = lib.mkDefault true;
  };
}
