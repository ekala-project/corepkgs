{
  lib,
  stdenv,
  fetchFromGitHub,
  autoreconfHook,
  python3,
  runUnitTests,

  # for passthru.tests
  ninja,
  php,
  spamassassin ? null,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "re2c";
  version = "4.6";

  src = fetchFromGitHub {
    owner = "skvadrik";
    repo = "re2c";
    tag = finalAttrs.version;
    hash = "sha256-Ks6+67MpQOCYn4+GxTHA/7cG2Ayfa4S5cfSLd1U1kac=";
  };

  nativeBuildInputs = [
    autoreconfHook
    python3
  ];

  preCheck = ''
    patchShebangs run_tests.py
  '';

  passthru = {
    # Skip non-release tags like `python-experimental`.
    ekapkgs-update.version-regex = "([0-9.]+)";
    tests = {
      inherit ninja php;
      unittests = runUnitTests finalAttrs.finalPackage;
    }
    // lib.optionalAttrs (spamassassin != null) { inherit spamassassin; };
  };

  meta = {
    description = "Tool for writing very fast and very flexible scanners";
    homepage = "https://re2c.org";
    license = lib.licenses.publicDomain;
    platforms = lib.platforms.all;
  };
})
