# dconf — low-level configuration system used by GSettings
#
# Makes the dconf GSettings backend available so GTK/GNOME applications
# (and xdg-desktop-portal's settings interface) persist settings, and
# optionally ships system-wide default databases.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.programs.dconf;

  # Compile a database from { "<path>" = { <key> = "<GVariant text>"; }; }
  mkDatabase =
    name: settings:
    pkgs.runCommand "dconf-db-${name}" { nativeBuildInputs = [ cfg.package ]; } ''
      mkdir keyfiles
      cp ${pkgs.writeText "dconf-${name}-keyfile" (generators.toINI { } settings)} keyfiles/00-ekaos
      dconf compile "$out" keyfiles
    '';

  defaultUserProfile = ''
    user-db:user
    ${concatMapStringsSep "\n" (db: "system-db:${db}") (attrNames cfg.databases)}
  '';
in

{
  options.programs.dconf = {
    enable = mkEnableOption "dconf, the GSettings configuration backend";

    package = mkOption {
      type = types.package;
      default = pkgs.dconf;
      defaultText = literalExpression "pkgs.dconf";
      description = "The dconf package to use.";
    };

    profiles = mkOption {
      type = types.attrsOf (types.either types.path types.lines);
      default = { };
      example = {
        user = ''
          user-db:user
          system-db:local
        '';
      };
      description = ''
        dconf profiles written to /etc/dconf/profile/<name>, as a file or as
        text. When `databases` is non-empty and no `user` profile is given, a
        `user` profile listing the user database followed by every system
        database is generated.
      '';
    };

    databases = mkOption {
      type = types.attrsOf (types.attrsOf (types.attrsOf types.str));
      default = { };
      example = {
        local = {
          "org/gnome/desktop/interface" = {
            color-scheme = "'prefer-dark'";
            gtk-theme = "'Adwaita-dark'";
          };
        };
      };
      description = ''
        System databases compiled into /etc/dconf/db/<name>. Values are
        GVariant text, so strings need their own quotes. Users' own settings
        take precedence over these defaults.
      '';
    };
  };

  config = mkIf cfg.enable {
    programs.dconf.profiles = mkIf (cfg.databases != { }) {
      user = mkDefault defaultUserProfile;
    };

    environment.etc =
      mapAttrs' (
        name: profile:
        nameValuePair "dconf/profile/${name}" (
          if isPath profile || isDerivation profile then { source = profile; } else { text = profile; }
        )
      ) cfg.profiles
      // mapAttrs' (
        name: settings: nameValuePair "dconf/db/${name}" { source = mkDatabase name settings; }
      ) cfg.databases;

    # D-Bus activated writer service (ca.desrt.dconf)
    services.dbus.packages = [ cfg.package ];

    # GIO backend so GSettings stores values in dconf instead of memory
    environment.sessionVariables.GIO_EXTRA_MODULES = [ "${cfg.package.lib}/lib/gio/modules" ];

    environment.systemPackages = [ cfg.package ];
  };
}
