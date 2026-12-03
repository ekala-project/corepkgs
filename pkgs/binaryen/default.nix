{
  lib,
  stdenv,
  cmake,
  python3,
  fetchFromGitHub,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "binaryen";
  version = "134";

  src = fetchFromGitHub {
    owner = "WebAssembly";
    repo = "binaryen";
    tag = "version_${finalAttrs.version}";
    hash = "sha256-P8w65jV2uOng25tr2lPhLjA8VD9JJpEf3vIE83QPsTY=";
  };

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    python3
  ];

  cmakeEntries = {
    BUILD_TESTS = "0";
  };

  meta = {
    homepage = "https://github.com/WebAssembly/binaryen";
    description = "Compiler infrastructure and toolchain library for WebAssembly, in C++";
    platforms = lib.platforms.all;
    license = lib.licenses.asl20;
  };
})
