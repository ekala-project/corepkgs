{
  lib,
  stdenv,
  fetchurl,
  meson,
  python3,
  ninja,
  fixedPoint ? false,
  withCustomModes ? true,
  withIntrinsics ? stdenv.hostPlatform.isAarch || stdenv.hostPlatform.isx86,
  withAsm ? false,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libopus";
  version = "1.6.1";

  src = fetchurl {
    url = "https://downloads.xiph.org/releases/opus/opus-${finalAttrs.version}.tar.gz";
    hash = "sha256-b/y1kyB76SWE3xWzJGbtZLvsmRCfAHyCIF8BlFckEaE=";
  };

  postPatch = ''
    patchShebangs meson/
  '';

  outputs = [
    "out"
    "dev"
  ];

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    python3
    ninja
  ];

  mesonEntries = {
    fixed-point = fixedPoint;
    custom-modes = withCustomModes;
  };

  mesonFeatures = {
    intrinsics = withIntrinsics;
    rtcd = withIntrinsics || withAsm;
    asm = withAsm;
    docs = false;
  };

  passthru.tests = lib.optionalAttrs (!stdenv.hostPlatform.isi686 && !stdenv.hostPlatform.isAarch32) {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "Open, royalty-free, highly versatile audio codec";
    homepage = "https://opus-codec.org/";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.all;
    identifiers.cpeParts = {
      vendor = "xiph.org";
      product = "opus";
    };
  };
})
