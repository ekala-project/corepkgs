{ mkManyVariants, callPackage }:

mkManyVariants {
  variants = ./variants.nix;
  aliases = { };
  name = "libgit2";
  defaultSelector = (p: p.v2_0);
  genericBuilder = ./generic.nix;
  inherit callPackage;
}
