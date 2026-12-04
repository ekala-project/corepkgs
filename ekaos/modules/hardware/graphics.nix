# Graphics driver configuration
# Exposes OpenGL/EGL/GBM/Vulkan drivers at /run/opengl-driver (and
# /run/opengl-driver-32), where libglvnd, vulkan-loader and Mesa look
# for them (see mesa.passthru.driverLink).
# Ported from nixos/modules/hardware/graphics.nix.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.hardware.graphics;

  driversEnv = pkgs.buildEnv {
    name = "graphics-drivers";
    paths = [ cfg.package ] ++ cfg.extraPackages;
  };

  driversEnv32 = pkgs.pkgsi686Linux.buildEnv {
    name = "graphics-drivers-32bit";
    paths = [ cfg.package32 ] ++ cfg.extraPackages32;
  };
in
{
  options.hardware.graphics = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable hardware accelerated graphics drivers.

        Links the drivers from {option}`hardware.graphics.package` and
        {option}`hardware.graphics.extraPackages` into
        {file}`/run/opengl-driver`, where OpenGL, EGL, GBM and Vulkan
        applications look for them.
      '';
    };

    enable32Bit = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to also install 32-bit drivers into
        {file}`/run/opengl-driver-32`, for 32-bit applications such as
        Steam and Wine. Only supported on x86_64.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.mesa;
      defaultText = lib.literalExpression "pkgs.mesa";
      description = "The main graphics driver package.";
    };

    package32 = lib.mkOption {
      type = lib.types.package;
      default = pkgs.pkgsi686Linux.mesa;
      defaultText = lib.literalExpression "pkgs.pkgsi686Linux.mesa";
      description = ''
        The 32-bit graphics driver package, used when
        {option}`hardware.graphics.enable32Bit` is set.
      '';
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "with pkgs; [ intel-media-driver libvdpau-va-gl ]";
      description = ''
        Additional driver packages (VA-API, VDPAU, OpenCL ICDs, vendor GL
        drivers, ...) to link into {file}`/run/opengl-driver`.
      '';
    };

    extraPackages32 = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "with pkgs.pkgsi686Linux; [ intel-media-driver ]";
      description = ''
        Additional 32-bit driver packages to link into
        {file}`/run/opengl-driver-32`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.enable32Bit -> pkgs.stdenv.hostPlatform.isx86_64;
        message = "`hardware.graphics.enable32Bit` is only supported on an x86_64 system.";
      }
    ];

    # /run is a tmpfs: the rules are applied at boot and on every activation.
    tmpfiles.rules = [
      {
        type = "symlink";
        path = "/run/opengl-driver";
        target = "${driversEnv}";
      }
    ]
    ++ (
      if cfg.enable32Bit then
        [
          {
            type = "symlink";
            path = "/run/opengl-driver-32";
            target = "${driversEnv32}";
          }
        ]
      else
        [
          {
            type = "remove";
            path = "/run/opengl-driver-32";
          }
        ]
    );
  };
}
