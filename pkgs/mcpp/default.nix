{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "mcpp";
  version = "2.7.2.3";

  src = fetchFromGitHub {
    owner = "museoa";
    repo = "mcpp";
    tag = finalAttrs.version;
    hash = "sha256-g+dqyC9Aik9vxqmixRKzV5GCLiw2tk8mJDHJ/HyiHKw=";
  };

  env = lib.optionalAttrs stdenv.cc.isGNU {
    NIX_CFLAGS_COMPILE = "-Wno-error=incompatible-pointer-types";
  };

  patches = [
    ./readlink.patch
  ];

  configureFlags = [ "--enable-mcpplib" ];

  # The repo carries Debian packaging tags (`debian/2.7.2-5.3`); only track plain release tags
  passthru.ekapkgs-update.version-regex = "^([0-9]+(?:\\.[0-9]+)+)$";

  meta = {
    homepage = "https://github.com/museoa/mcpp";
    description = "Matsui's C preprocessor";
    mainProgram = "mcpp";
    license = lib.licenses.bsd2;
    platforms = lib.platforms.unix;
  };
})
