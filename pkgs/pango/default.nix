{
  lib,
  stdenv,
  fetchurl,
  pkg-config,
  cairo,
  harfbuzz,
  libintl,
  libthai,
  fribidi,
  makeFontsConf,
  fonts,
  meson,
  ninja,
  glib,
  python3,
  docutils,
  gobject-introspection,
  withIntrospection ?
    lib.meta.availableOn stdenv.hostPlatform gobject-introspection
    && stdenv.hostPlatform.emulatorAvailable buildPackages,
  buildPackages,
  shared-mime-info,
  x11Support ? !stdenv.hostPlatform.isDarwin,
  libxft,
  testers,

  # for passthru.tests
  vala,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "pango";
  version = "1.59.0";

  outputs = [
    "bin"
    "out"
    "dev"
  ];

  src = fetchurl {
    url = "mirror://gnome/sources/pango/${lib.versions.majorMinor finalAttrs.version}/pango-${finalAttrs.version}.tar.xz";
    hash = "sha256-g+JKjLf6QsemeXib2Xkxecnxd3Uk8l4wG3fv19Hyu8A=";
  };

  depsBuildBuild = [
    pkg-config
  ];

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    ninja
    glib
    pkg-config
    python3
    docutils
  ]
  ++ lib.optionals withIntrospection [
    gobject-introspection
  ];

  buildInputs = [
    fribidi
    libthai
  ];

  propagatedNativeBuildInputs = [
    shared-mime-info
  ];

  propagatedBuildInputs = [
    cairo
    glib
    harfbuzz
  ]
  ++ lib.optional (libintl != null) libintl
  ++ lib.optionals x11Support [
    libxft
  ];

  mesonEntries = {
    documentation = false;
    man-pages = true;
  };

  mesonFeatures = {
    introspection = withIntrospection;
    xft = x11Support;
  };

  env.FONTCONFIG_FILE = makeFontsConf {
    fontDirectories = [ fonts.dejavu ];
  };

  passthru.tests = {
    pkg-config = testers.hasPkgConfigModules {
      package = finalAttrs.finalPackage;
    };
    testLink = testers.pkg-config.testLink { package = finalAttrs.finalPackage; };
    inherit vala;
  };

  passthru.ekapkgs-update = {
    github-repo = "GNOME/pango";
    version-regex = "^([0-9]+\\.[0-9]+\\.[0-9]+)$";
  };

  meta = {
    description = "Library for laying out and rendering of text, with an emphasis on internationalization";
    homepage = "https://www.pango.org/";
    license = lib.licenses.lgpl2Plus;
    platforms = lib.platforms.unix;
    pkgConfigModules = [
      "pango"
      "pangocairo"
      "pangofc"
      "pangoft2"
      "pangoot"
    ];
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "gnome" finalAttrs.version;
  };
})
