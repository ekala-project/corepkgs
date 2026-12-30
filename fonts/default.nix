# Font package scope (`pkgs.fonts`), see EEP 0052.
#
# A package belongs here only if its outputs are font files plus font
# metadata (fonts.dir, fontconfig snippets, licenses, docs): no executables
# and no libraries. Attribute names drop `-fonts`/`_ttf`/`font-` affixes,
# and pnames carry a `font-` prefix so store paths stay unambiguous.
#
# Downstream repos (ekapkgs) inject packages via config.overlays.fonts.
{
  lib,
  pkgs,
  config,
}:

let
  inherit (lib) makeScope composeManyExtensions extends;

  extensions = composeManyExtensions (
    [ (lib.packageSets.mkAutoCalledPackageDir ./pkgs) ] ++ config.overlays.fonts
  );
in
makeScope pkgs.newScope (extends extensions (_self: { }))
