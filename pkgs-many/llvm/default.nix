{ mkManyVariants, callPackage }:

mkManyVariants {
  variants = ./variants.nix;
  aliases = { };
  # Default to v22 (LLVM 22.1.8)
  defaultSelector = (p: p.v23);
  genericBuilder = ./generic.nix;
  inherit callPackage;
}
