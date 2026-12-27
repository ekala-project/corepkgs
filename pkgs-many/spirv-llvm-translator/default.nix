{ mkManyVariants, callPackage }:

mkManyVariants {
  variants = ./variants.nix;
  aliases = { };
  # Default to v23, matching the default LLVM version
  defaultSelector = (p: p.v23);
  genericBuilder = ./generic.nix;
  inherit callPackage;
}
