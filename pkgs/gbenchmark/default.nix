{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  gtest,

  prometheus-cpp ? null,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "gbenchmark";
  version = "1.10.0";

  outputs = [
    "out"
    "dev"
  ];

  src = fetchFromGitHub {
    owner = "google";
    repo = "benchmark";
    tag = "v${finalAttrs.version}";
    hash = "sha256-yJzrkJxJUtCXmBJK474mu4MHJTT6ZnNnBRNwuCkRHEo=";
  };

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    ninja
  ];

  buildInputs = [ gtest ];

  cmakeEntries = {
    BENCHMARK_USE_BUNDLED_GTEST = false;
    BENCHMARK_ENABLE_WERROR = false;
  };

  # We ran into issues with gtest 1.8.5 conditioning on
  # `#if __has_cpp_attribute(maybe_unused)`, which was, for some
  # reason, going through even when C++14 was being used and
  # breaking the build on Darwin by triggering errors about using
  # C++17 features.
  #
  # This might be a problem with our Clang, as it does not reproduce
  # with Xcode, but we just work around it by silencing the warning.
  env.NIX_CFLAGS_COMPILE = lib.optionalString stdenv.cc.isClang "-Wno-c++17-attribute-extensions";

  # locale_impermeability_test fails in the sandbox due to missing locale data
  checkPhase = ''
    ctest --force-new-ctest-process --exclude-regex locale_impermeability_test
  '';

  passthru.tests = {
    inherit prometheus-cpp;
  }
  # Tests fail on 32-bit due to not enough precision
  // lib.optionalAttrs stdenv.hostPlatform.is64bit {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "Microbenchmark support library";
    homepage = "https://github.com/google/benchmark";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux ++ lib.platforms.darwin ++ lib.platforms.freebsd;
    identifiers.cpeParts = {
      vendor = "google";
      product = "benchmark";
    };
  };
})
