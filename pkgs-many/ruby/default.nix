{ mkManyVariants, callPackage }:

mkManyVariants {
  variants = ./variants.nix;
  aliases = {
    # major.minor aliases pointing to the latest patch release
    v3_3 = "v3_3_14";
    v3_4 = "v3_4_13";
    v4_0 = "v4_0_10";
  };
  defaultSelector = (p: p.v4_0);
  genericBuilder = ./generic.nix;
  inherit callPackage;
}
