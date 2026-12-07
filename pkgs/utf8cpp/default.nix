{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "utf8cpp";
  version = "5.0.1";

  src = fetchFromGitHub {
    owner = "nemtrif";
    repo = "utfcpp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Ot19wW+8B3G5+2BmG3T6ET7uaCkV5+FFwatPt5gUXkE=";
  };

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
  ];

  cmakeEntries = {
    UTF8CPP_ENABLE_TESTS = false;
  };

  meta = {
    homepage = "https://github.com/nemtrif/utfcpp";
    description = "UTF-8 with C++ in a Portable Way";
    license = lib.licenses.boost;
    platforms = lib.platforms.all;
  };
})
