{
  stdenv,
  lib,
  pkg-config,
  cmake,
  fetchurl,
  zlib,
  bzip2,
  file,
  elfutils,
  libarchive,
  readline,
  audit,
  popt,
  xz,
  python3,
  lua,
  llvmPackages,
  sqlite,
  zstd,
  libcap,
  openssl,
  rpm-sequoia,
  gettext,
  systemd,
  bubblewrap,
  autoconf,
  gnupg,

  # Disable the unshare RPM plugin, which can be useful if
  # RPM is ran within the Nix sandbox.
  disableUnshare ? true,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "rpm";
  version = "4.20.1";

  src = fetchurl {
    url = "https://ftp.osuosl.org/pub/rpm/releases/rpm-${lib.versions.majorMinor finalAttrs.version}.x/rpm-${finalAttrs.version}.tar.bz2";
    hash = "sha256-UmR+EmODZFM6tnHLyOSFyW+fCIidk/4O0QSmYyZhEk8=";
  };

  postPatch = ''
    sed -i 's#''${Python3_SITEARCH}#${placeholder "out"}/${python3.sitePackages}#' python/CMakeLists.txt
    sed -i 's#PATHS ENV MYPATH#PATHS ENV PATH#' CMakeLists.txt
  ''
  # clang: error: unknown argument: '-fhardened'
  + lib.optionalString stdenv.cc.isClang ''
    substituteInPlace CMakeLists.txt \
      --replace-fail "-fhardened" ""
  '';

  outputs = [
    "out"
    "man"
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    "dev"
  ];
  separateDebugInfo = true;

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    pkg-config
    autoconf
    python3
    gettext
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ bubblewrap ];
  buildInputs = [
    bzip2
    zlib
    zstd
    file
    libarchive
    xz
    # CMake 3.31 FindLua rejects Lua 5.5 (not in its known-version list).
    lua.v5_4
    sqlite
    openssl
    readline
    rpm-sequoia
    gnupg
  ]
  ++ lib.optional stdenv.cc.isClang llvmPackages.openmp
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libcap
    audit
    systemd
  ];

  patches = lib.optionals stdenv.hostPlatform.isDarwin [
    ./sighandler_t-macos.patch
  ];

  cmakeEntries = {
    WITH_DBUS = false;
    # libselinux is missing propagatedBuildInputs
    WITH_SELINUX = false;

    CMAKE_INSTALL_LOCALSTATEDIR = "/var";

    ${if stdenv.hostPlatform.isLinux then "MKTREE_BACKEND" else null} = "rootfs";

    # Test suite rely on either podman or bubblewrap
    ${if !stdenv.hostPlatform.isLinux then "ENABLE_TESTSUITE" else null} = false;
    ${if !stdenv.hostPlatform.isLinux then "WITH_CAP" else null} = false;
    ${if !stdenv.hostPlatform.isLinux then "WITH_AUDIT" else null} = false;
    ${if !stdenv.hostPlatform.isLinux then "WITH_ACL" else null} = false;

    ${if stdenv.hostPlatform.isDarwin then "WITH_LIBELF" else null} = false;
    ${if stdenv.hostPlatform.isDarwin then "WITH_LIBDW" else null} = false;

    ${if disableUnshare then "HAVE_UNSHARE" else null} = false;
  };

  # rpm/rpmlib.h includes popt.h, and then the pkg-config file mentions these as linkage requirements
  propagatedBuildInputs = [
    popt
  ]
  ++ lib.optional (lib.meta.availableOn stdenv.hostPlatform elfutils) elfutils;

  meta = {
    homepage = "https://www.rpm.org/";
    license = with lib.licenses; [
      gpl2Plus
      lgpl21Plus
    ];
    description = "RPM package manager";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "rpm" finalAttrs.version;
  };
})
