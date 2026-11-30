# Static user and group ids for the accounts ekaos modules create
#
# /etc/passwd and /etc/group are generated at evaluation time, with no
# allocation state on disk, so a system account's id has to be fixed in
# the configuration: one that changed between generations would leave
# the service's files owned by someone else.
#
# Numbers are NixOS's where it has (or had) one, so state moved from a
# NixOS machine keeps its ownership. Ids NixOS never assigned are taken
# from 900 upward, above everything NixOS uses below 1000.
{ lib, ... }:

{
  options.ids = {
    uids = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      internal = true;
      description = "The user ids used by ekaos modules.";
    };

    gids = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      internal = true;
      description = "The group ids used by ekaos modules.";
    };
  };

  config.ids = {
    uids = {
      polkituser = 28; # NixOS's
      bind = 53; # NixOS's, before it went dynamic
      transmission = 70; # NixOS's
      postgres = 71;
      nix-ssh = 104; # NixOS's, before it went dynamic
      gdm = 132; # NixOS's
      dnsmasq = 141; # NixOS's, before it went dynamic
      tss = 176; # NixOS's, before it went dynamic
      redis = 181; # NixOS's, before it went dynamic
      plex = 193; # NixOS's
      syncthing = 237; # NixOS's
      ipfs = 261; # NixOS's
      unbound = 900;
      fwupd-refresh = 901;
      lp = 902; # NixOS's 4 is messagebus here
      jackaudio = 903;
      lightdm = 904; # NixOS's 174 is the input group here
      colord = 905;
      gnome-remote-desktop = 906;
      bluealsa = 907;
      ollama = 908;
    };

    # lp, audio and the other base groups are builtins in users-groups.nix
    gids = {
      jackaudio = 17; # NixOS's
      polkituser = 28; # NixOS leaves the group dynamic
      bind = 53;
      transmission = 70;
      postgres = 71;
      docker = 131;
      gdm = 132;
      dnsmasq = 141;
      tss = 176;
      redis = 181;
      plex = 193;
      syncthing = 237;
      ipfs = 261;
      unbound = 900;
      fwupd-refresh = 901;
      libvirt = 902;
      i2c = 903;
      lightdm = 904;
      colord = 905;
      gnome-remote-desktop = 906;
      ollama = 908;
    };
  };
}
