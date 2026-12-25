{
  fetchFromGitHub,
  lib,
  nqp,
  perl,
  stdenv,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "rakudo";
  version = "2026.09";

  src = fetchFromGitHub {
    owner = "rakudo";
    repo = "rakudo";
    tag = finalAttrs.version;
    fetchSubmodules = true;
    hash = "sha256-osbAAdIIz5xZTjHznl1+1pi9l3gDV6mSSTxRLdLUALs=";
  };

  postPatch = ''
    substituteInPlace src/core.c/CompUnit/Repository/Installation.rakumod \
      --subst-var out
  '';

  patches = [
    ./rakudo-plain-wrapper.patch
  ];

  configureScript = "${lib.getExe perl} ./Configure.pl";
  configureFlags = [
    "--backends=moar"
    "--with-nqp=${lib.getExe nqp}"
  ];

  # Compiling blib/CORE.c.setting.moarvm intermittently segfaults when
  # built alongside other make jobs.
  enableParallelBuilding = false;

  meta = {
    description = "Raku implementation on top of Moar virtual machine";
    homepage = "https://rakudo.org";
    license = lib.licenses.artistic2;
    platforms = lib.platforms.unix;
    mainProgram = "rakudo";
  };
})
