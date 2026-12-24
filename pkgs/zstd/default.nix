{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch,
  cmake,
  bashNonInteractive,
  grep,
  fixDarwinDylibNames,
  file,
  legacySupport ? false,
  static ? stdenv.hostPlatform.isStatic, # generates static libraries *only*
  enableStatic ? static,
  # these need to be ran on the host, thus disable when cross-compiling
  buildContrib ? stdenv.hostPlatform == stdenv.buildPlatform,
  nix-update-script,

  # for passthru.tests
  libarchive,
  rocksdb,
  arrow-cpp ? null,
  libzip,
  curl,
  python3Packages,
  haskellPackages,
  testers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "zstd";
  version = "1.5.7";

  src = fetchFromGitHub {
    owner = "facebook";
    repo = "zstd";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };

  nativeBuildInputs = [
    cmake.minimal
    cmake.configurePhaseHook
  ]
  ++ lib.optional stdenv.hostPlatform.isDarwin fixDarwinDylibNames;
  buildInputs = lib.optional stdenv.hostPlatform.isUnix bashNonInteractive;

  patches = [
    # This patches makes sure we do not attempt to use the MD5 implementation
    # of the host platform when running the tests
    ./playtests-darwin.patch

    # Pull missing manpages update:
    #   https://github.com/facebook/zstd/pull/4302
    # TODO: remove with 1.5.8 release
    (fetchpatch {
      name = "man-fix.patch";
      url = "https://github.com/facebook/zstd/commit/6af3842118ea5325480b403213b2a9fbed3d3d74.patch";
      hash = "sha256-i+iv+owUXbKU3UtZBsjfj86kFB3TDlpcVDNsDX8dyZE=";
    })
  ];

  postPatch = lib.optionalString (!static) ''
    substituteInPlace build/cmake/CMakeLists.txt \
      --replace 'message(SEND_ERROR "You need to build static library to build tests")' ""
    substituteInPlace build/cmake/tests/CMakeLists.txt \
      --replace 'libzstd_static' 'libzstd_shared'
    sed -i \
      "1aexport ${lib.optionalString stdenv.hostPlatform.isDarwin "DY"}LD_LIBRARY_PATH=$PWD/build_/lib" \
      tests/playTests.sh
  '';

  cmakeEntries = {
    ZSTD_BUILD_SHARED = !static;
    ZSTD_BUILD_STATIC = enableStatic;
    ZSTD_BUILD_CONTRIB = buildContrib;
    ZSTD_PROGRAMS_LINK_SHARED = !static;
    ZSTD_LEGACY_SUPPORT = legacySupport;
    ZSTD_BUILD_TESTS = finalAttrs.doCheck or false;
  };

  cmakeDir = "../build/cmake";

  nativeCheckInputs = [ file ];
  checkPhase = ''
    # Patch shebangs for playTests
    patchShebangs ../programs/zstdgrep
    # local binaries do not have the correct rpath
    # ctest -R playTests # The only relatively fast test.
  '';

  preInstall = ''
    mkdir -p $bin/bin
    substituteInPlace ../programs/zstdgrep \
      --replace ":-grep" ":-${grep}/bin/grep" \
      --replace ":-zstdcat" ":-$bin/bin/zstdcat"

    substituteInPlace ../programs/zstdless \
      --replace "zstdcat" "$bin/bin/zstdcat"
  ''
  + lib.optionalString buildContrib (
    ''
      cp contrib/pzstd/pzstd $bin/bin/pzstd
    ''
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      install_name_tool -change @rpath/libzstd.1.dylib $out/lib/libzstd.1.dylib $bin/bin/pzstd
    ''
  );

  outputs = [
    "bin"
    "dev"
  ]
  ++ lib.optional stdenv.hostPlatform.isUnix "man"
  ++ [ "out" ];

  passthru = {
    updateScript = nix-update-script { };
    tests = {

      # Reverse dependencies

      inherit libarchive rocksdb;
      libzip = libzip.override { withZstd = true; };
      curl = curl.override { zstdSupport = true; };
      python-zstd = python3Packages.zstd;
      haskell-zstd = haskellPackages.zstd;
      haskell-hs-zstd = haskellPackages.hs-zstd;

      # Package tests (coherent with overrides)

      pkg-config = testers.hasPkgConfigModules { package = finalAttrs.finalPackage; };
      testLink = testers.pkg-config.testLink { package = finalAttrs.finalPackage; };
    }
    // lib.optionalAttrs (arrow-cpp != null) { inherit arrow-cpp; }
    # tests need to be ran on the host, thus disable when cross-compiling
    // lib.optionalAttrs (!stdenv.isCross) {
      build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
    };
  };

  meta = {
    description = "Zstandard real-time compression algorithm";
    longDescription = ''
      Zstd, short for Zstandard, is a fast lossless compression algorithm,
      targeting real-time compression scenarios at zlib-level compression
      ratio. Zstd can also offer stronger compression ratio at the cost of
      compression speed. Speed/ratio trade-off is configurable by small
      increment, to fit different situations. Note however that decompression
      speed is preserved and remain roughly the same at all settings, a
      property shared by most LZ compression algorithms, such as zlib.
    '';
    homepage = "https://facebook.github.io/zstd/";
    changelog = "https://github.com/facebook/zstd/blob/v${finalAttrs.version}/CHANGELOG";
    license = with lib.licenses; [ bsd3 ]; # Or, at your opinion, GPL-2.0-only.
    mainProgram = "zstd";
    platforms = lib.platforms.all;
    pkgConfigModules = [ "libzstd" ];
    identifiers.cpeParts = {
      vendor = "facebook";
      product = "zstandard";
    };
  };
})
