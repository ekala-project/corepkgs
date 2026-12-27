{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitLab,
  cairo,
  cmake,
  boost,
  curl,
  fontconfig,
  freetype,
  glib,
  harfbuzz,
  lcms2,
  libjpeg,
  libtiff,
  ninja,
  nss,
  openjpeg,
  pkg-config,
  python3,
  zlib,
  gobject-introspection,
  gpgme,
  gpgmeSupport ? false,
  introspectionSupport ? false,
  utils ? false,
  minimal ? false,
  suffix ? "glib",
  testers,
}:

let
  testData = fetchFromGitLab {
    domain = "gitlab.freedesktop.org";
    owner = "poppler";
    repo = "test";
    rev = "f0068e9c530017ad811d1f28b95f9b7f59264e37";
    hash = "sha256-Xf8duSh0r1o09b5BKB7mBvzrMfXYlzTuTOuK2ZCeItc=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "poppler-${suffix}";
  version = "26.11.0";

  outputs = [
    "out"
    "dev"
  ];

  src = fetchurl {
    url = "https://poppler.freedesktop.org/poppler-${finalAttrs.version}.tar.xz";
    hash = "sha256-QcMmgBYK3fWo3XqDDkhpwB6fa+4au5HkT6vRup14KPs=";
  };

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    ninja
    pkg-config
    python3
  ]
  ++ lib.optionals (!minimal) [
    glib # for glib-mkenums
  ];

  buildInputs = [
    boost
    harfbuzz
  ];

  # TODO: reduce propagation to necessary libs
  propagatedBuildInputs = [
    zlib
    freetype
    fontconfig
    libjpeg
    openjpeg
  ]
  ++ lib.optionals (!minimal) [
    cairo
    lcms2
    libtiff
    curl
    nss
  ]
  ++ lib.optionals introspectionSupport [
    gobject-introspection
  ]
  ++ lib.optionals gpgmeSupport [
    gpgme
  ];

  cmakeEntries = {
    ENABLE_UNSTABLE_API_ABI_HEADERS = true;
    ENABLE_GLIB = !minimal;
    ENABLE_CPP = !minimal;
    ENABLE_LIBCURL = !minimal;
    ENABLE_LCMS = !minimal;
    ENABLE_LIBTIFF = !minimal;
    ENABLE_NSS3 = !minimal;
    ENABLE_UTILS = utils;
    ENABLE_QT5 = false;
    ENABLE_QT6 = false;
    ENABLE_GPGME = gpgmeSupport;
  };

  cmakeBuildType = "Release";

  disallowedReferences = lib.optional finalAttrs.finalPackage.doCheck testData;

  preConfigure = lib.optionalString finalAttrs.finalPackage.doCheck ''
    # The test data directory needs to be writable during the test phase.
    mkdir -p $TMPDIR/testdata
    cp -r --no-preserve=mode ${testData}/* $TMPDIR/testdata
    setCMakeEntry TESTDATADIR "$TMPDIR/testdata"
  '';

  passthru = {
    inherit testData;
    tests.testLink = testers.pkg-config.testLink { package = finalAttrs.finalPackage; };
    tests.build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    homepage = "https://poppler.freedesktop.org/";
    changelog = "https://gitlab.freedesktop.org/poppler/poppler/-/blob/poppler-${finalAttrs.version}/NEWS";
    description = "PDF rendering library";
    longDescription = ''
      Poppler is a PDF rendering library based on the xpdf-3.0 code base. In
      addition it provides a number of tools that can be installed separately.
    '';
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.all;
    pkgConfigModules = [
      "poppler"
    ]
    ++ lib.optionals (!minimal) [ "poppler-cpp" ]
    ++ lib.optionals introspectionSupport [ "poppler-glib" ];
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "freedesktop" finalAttrs.version;
  };
})
