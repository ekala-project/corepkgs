# TeX Live module
{
  config,
  lib,
  pkgs,
  ...
}:

let
  langLib = import ./lib.nix { inherit lib; };
  mod = langLib.mkLanguageModule {
    name = "texlive";
    defaultPackage = pkgs: pkgs.texlive.combined.scheme-medium;
  };
in

mod { inherit config lib pkgs; }
