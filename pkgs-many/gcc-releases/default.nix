{ mkManyVariants, callPackage }:

mkManyVariants {
  variants = ./variants.nix;
  aliases = { };
  defaultSelector = (p: p.v16);
  genericBuilder = ./generic.nix;
  inherit callPackage;
}
