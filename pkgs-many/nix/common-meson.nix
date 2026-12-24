{
  lib,
  fetchFromGitHub,
  version,
  suffix ? "",
  hash ? null,
  src ? fetchFromGitHub {
    owner = "NixOS";
    repo = "nix";
    tag = version;
    inherit hash;
  },
  patches ? [ ],
  self_attribute_name,
}@args:
assert (hash == null) -> (src != null);
{
  stdenv,
  bison,
  boehmgc,
  boost,
  brotli,
  busybox-sandbox-shell,
  bzip2,
  callPackage,
  cmake,
  curl,
  doxygen,
  editline,
  flex,
  git,
  gtest,
  jq,
  lib,
  libarchive,
  libblake3,
  libcpuid,
  libgit2,
  libsodium,
  lowdown,
  lowdown-unsandboxed,
  toml11,
  man-db,
  meson,
  ninja,
  mdbook,
  nlohmann_json,
  openssl,
  perl,
  python3,
  pkg-config,
  rapidcheck,
  rsync,
  sqlite,
  util-linuxMinimal,
  xz,
  enableDocumentation ? stdenv.buildPlatform.canExecute stdenv.hostPlatform,
  enableStatic ? stdenv.hostPlatform.isStatic,
  withAWS ?
    lib.meta.availableOn stdenv.hostPlatform aws-c-common
    && !enableStatic
    && (stdenv.hostPlatform.isLinux || stdenv.hostPlatform.isDarwin),
  aws-c-common,
  aws-sdk-cpp,
  withLibseccomp ? lib.meta.availableOn stdenv.hostPlatform libseccomp,
  libseccomp,

  confDir,
  stateDir,
  storeDir,

  # passthru tests
  pkgsi686Linux,
  pkgsStatic,
  runCommand,
  pkgs,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "nix";

  version = "${version}${suffix}";
  VERSION_SUFFIX = suffix;

  inherit src patches;

  outputs = [
    "out"
    "dev"
  ]
  ++ lib.optionals enableDocumentation [
    "man"
    "doc"
  ];

  hardeningDisable = [
    "shadowstack"
  ]
  ++ lib.optional stdenv.hostPlatform.isMusl "fortify";

  nativeCheckInputs = [
    git
    man-db
  ];

  nativeBuildInputs = [
    bison
    cmake
    flex
    jq
    meson
    meson.configurePhaseHook
    ninja
    pkg-config
    rsync
  ]
  ++ lib.optionals enableDocumentation [
    (lib.getBin lowdown-unsandboxed)
    mdbook
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    util-linuxMinimal
  ]
  ++ lib.optionals enableDocumentation [
    python3
    doxygen
  ];

  buildInputs = [
    boost
    brotli
    bzip2
    curl
    editline
    libgit2
    libsodium
    lowdown
    openssl
    sqlite
    toml11
    xz
  ]
  ++ lib.optionals (lib.versionAtLeast version "2.26") [
    libblake3
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86_64 [
    libcpuid
  ]
  ++ lib.optionals withLibseccomp [
    libseccomp
  ]
  ++ lib.optionals withAWS [
    aws-sdk-cpp
  ];

  propagatedBuildInputs = [
    boehmgc
    nlohmann_json
    libarchive
  ];

  checkInputs = [
    gtest
    rapidcheck
  ];

  postPatch = ''
    patchShebangs --build tests
  '';

  preConfigure =
    # Copy libboost_context so we don't get all of Boost in our closure.
    # https://github.com/NixOS/nixpkgs/issues/45462
    lib.optionalString (!enableStatic) ''
      mkdir -p $out/lib
      cp -pd ${boost}/lib/{libboost_context*,libboost_thread*,libboost_system*} $out/lib
      rm -f $out/lib/*.a
      ${lib.optionalString stdenv.hostPlatform.isLinux ''
        chmod u+w $out/lib/*.so.*
        patchelf --set-rpath $out/lib:${lib.getLib stdenv.cc.cc}/lib $out/lib/libboost_thread.so.*
      ''}
    '';

  mesonFeatures = {
    "libutil:cpuid" = stdenv.hostPlatform.isx86_64;
    "libstore:seccomp-sandboxing" = withLibseccomp;
  };

  mesonEntries = {
    unit-tests = stdenv.buildPlatform.canExecute stdenv.hostPlatform && (finalAttrs.doCheck or false);
    bindings = false;
    "libstore:store-dir" = storeDir;
    "libstore:localstatedir" = stateDir;
    "libstore:sysconfdir" = confDir;
    "libstore:embedded-sandbox-shell" = stdenv.hostPlatform.isLinux && stdenv.hostPlatform.isStatic;
    doc-gen = enableDocumentation;
  }
  // lib.optionalAttrs stdenv.hostPlatform.isLinux {
    "libstore:sandbox-shell" = "${busybox-sandbox-shell}/bin/busybox";
    # RISC-V support in progress https://github.com/seccomp/libseccomp/pull/50
  };

  # socket path becomes too long otherwise
  preInstallCheck =
    lib.optionalString stdenv.hostPlatform.isDarwin ''
      export TMPDIR=$NIX_BUILD_TOP
    ''
    # See https://github.com/NixOS/nix/issues/5687
    + lib.optionalString (stdenv.hostPlatform.system == "aarch64-linux") ''
      echo "exit 0" > tests/functional/flakes/show.sh
    ''
    + ''
      # nixStatic otherwise does not find its man pages in tests.
      export MANPATH=$man/share/man:$MANPATH
    '';

  separateDebugInfo = stdenv.hostPlatform.isLinux && !enableStatic;

  passthru = {
    inherit aws-sdk-cpp boehmgc;

    # TODO:
    perl-bindings = perl.pkgs.toPerlModule (
      callPackage ./nix-perl.nix {
        nix = finalAttrs.finalPackage;
      }
    );

    tests =
      import ./tests.nix {
        inherit
          runCommand
          version
          src
          lib
          stdenv
          pkgs
          pkgsi686Linux
          pkgsStatic
          self_attribute_name
          ;
        nix = finalAttrs.finalPackage;
      }
      // {
        build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
      };
  };

  # point 'nix edit' and ofborg at the file that defines the attribute,
  # not this common file.
  pos = builtins.unsafeGetAttrPos "version" args;
  meta = {
    description = "Powerful package manager that makes package management reliable and reproducible";
    longDescription = ''
      Nix is a powerful package manager for Linux and other Unix systems that
      makes package management reliable and reproducible. It provides atomic
      upgrades and rollbacks, side-by-side installation of multiple versions of
      a package, multi-user package management and easy setup of build
      environments.
    '';
    homepage = "https://nixos.org/";
    license = lib.licenses.lgpl21Plus;
    platforms = lib.platforms.unix;
    # Gets stuck in functional-tests in cross-trunk jobset and doesn't timeout
    # https://hydra.nixos.org/build/298175022
    # probably https://github.com/NixOS/nix/issues/13042
    broken =
      (stdenv.hostPlatform.system == "i686-linux" && stdenv.buildPlatform != stdenv.hostPlatform)
      || lib.versionOlder version "2.29"; # nix < 2.29 is incompatible with current meson
    outputsToInstall = [ "out" ] ++ lib.optional enableDocumentation "man";
    mainProgram = "nix";
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "nixos" version;
  };
})
