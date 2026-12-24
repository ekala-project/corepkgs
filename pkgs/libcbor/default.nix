{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  cmocka,

  # for passthru.tests
  libfido2,
  mysql80,
  openssh,
  systemd,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libcbor";
  version = "0.15.1";

  src = fetchFromGitHub {
    owner = "PJK";
    repo = "libcbor";
    tag = "v${finalAttrs.version}";
    hash = "sha256-PC5PRysvhDXkFJgtBt/jGvg3hmqpFXVS+KeiyQ4bq9c=";
  };

  outputs = [
    "out"
    "dev"
  ];

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
  ];

  buildInputs = [
    cmocka # cmake expects cmocka module
  ];

  # BUILD file already exists in the source; this causes issues on
  # case‐insensitive Darwin systems.
  cmakeBuildDir = "build.dir";

  cmakeEntries = {
    ${if finalAttrs.finalPackage.doCheck then "WITH_TESTS" else null} = true;
    ${if !stdenv.hostPlatform.isStatic then "BUILD_SHARED_LIBS" else null} = true;
  };

  nativeCheckInputs = [ cmocka ];

  passthru.tests = {
    inherit libfido2 mysql80;
    openssh = (openssh.override { withFIDO = true; });
    systemd = (
      systemd.override {
        withFido2 = true;
        withCryptsetup = true;
      }
    );
  }
  # Tests are restricted while pkgsStatic.cmocka is broken. Tracked at:
  # https://github.com/NixOS/nixpkgs/issues/213623
  // lib.optionalAttrs (!stdenv.hostPlatform.isStatic && !stdenv.isCross) {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "CBOR protocol implementation for C and others";
    homepage = "https://github.com/PJK/libcbor";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "libcbor_project" finalAttrs.version;
  };
})
