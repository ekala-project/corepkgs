{
  stdenv,
  lib,
  fetchurl,
  pkg-config,
  expat,
  enableSystemd ? lib.meta.availableOn stdenv.hostPlatform systemdMinimal,
  systemdMinimal,
  audit,
  libcap_ng,
  libapparmor,
  dbus,
  docbook-xml-dtd,
  docbook-xsl-nons,
  libxslt,
  meson,
  ninja,
  python3,
  x11Support ? (stdenv.hostPlatform.isLinux || stdenv.hostPlatform.isDarwin),
  writeText,
  libx11,
  libsm,
  libice,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "dbus";
  version = "1.16.4";

  outputs = [
    "out"
    "dev"
    "lib"
    "doc"
    "man"
  ];

  separateDebugInfo = true;

  src = fetchurl {
    url = "https://dbus.freedesktop.org/releases/dbus/dbus-${finalAttrs.version}.tar.xz";
    sha256 = "sha256-0IsFUmwst5ZqX7eSENYRKxrKPRNfMVwbMC4UtLApfaw=";
  };

  patches = [
    # Implement getgrouplist for platforms where it is not available (e.g. Illumos/Solaris)
    ./implement-getgrouplist.patch

    # Add a Meson configuration option that will allow us to use a different
    # `datadir` for installation from the one that will be compiled into dbus.
    # This is necessary to allow NixOS to manage dbus service definitions,
    # since the `datadir` in the package will be immutable. But we still want
    # to install the files to the latter, since there is no other suitable
    # place for the project to install them.
    #
    # We will also just remove installation of empty `${runstatedir}/dbus`
    # and `${localstatedir}/lib/dbus` since these are useless in the package.
    ./meson-install-dirs.patch
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    # Fixes Darwin issues like:
    # dyld[29056]: Library not loaded: @rpath/libdbus-1.3.dylib
    #   Referenced from: <...> /nix/store/.../bin/dbus-run-session
    #   Reason: no LC_RPATH's found
    ./set-install_rpath.patch
  ];

  strictDeps = true;

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    ninja
    pkg-config
    docbook-xml-dtd.v4_4
    docbook-xsl-nons
    libxslt # for xsltproc
    python3
  ];

  buildInputs = [
    expat
  ]
  ++ lib.optionals x11Support [
    libx11
    libice
    libsm
  ]
  ++ lib.optional enableSystemd systemdMinimal
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    audit
    libapparmor
    libcap_ng
  ];
  # ToDo: optional selinux?

  __darwinAllowLocalNetworking = true;

  env = lib.optionalAttrs stdenv.hostPlatform.isStatic {
    NIX_LDFLAGS = "-lcap-ng";
  };

  mesonEntries = {
    install_datadir = "${placeholder "out"}/share";
    runtime_dir = "/run";
    install_sysconfdir = "${placeholder "out"}/etc";
    launchd_agent_dir = "${placeholder "out"}/Library/LaunchAgents";
    session_socket_dir = "/tmp";
    systemd_system_unitdir = "${placeholder "out"}/etc/systemd/system";
    systemd_user_unitdir = "${placeholder "out"}/etc/systemd/user";
    c_args = "-Wno-error=incompatible-pointer-types";
    ${if stdenv.hostPlatform.isDarwin then "dbus_session_bus_listen_address" else null} =
      "unix:tmpdir=/tmp";
  };

  mesonFeatures = {
    doxygen_docs = false;
    ducktype_docs = false;
    qt_help = false;
    relocation = false;
    modular_tests = false;
    x11_autolaunch = x11Support;
    apparmor = stdenv.hostPlatform.isLinux;
    epoll = stdenv.hostPlatform.isLinux;
    inotify = stdenv.hostPlatform.isLinux;
    libaudit = stdenv.hostPlatform.isLinux;
    kqueue = stdenv.hostPlatform.isDarwin || stdenv.hostPlatform.isBSD;
    launchd = stdenv.hostPlatform.isDarwin;
    systemd = enableSystemd;
    selinux = false;
  };

  mesonFlags = [
    "--libexecdir=${placeholder "out"}/libexec"
    "--datadir=/etc"
    "--localstatedir=/var"
    "--sysconfdir=/etc"
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    # `launchctl` is only needed at runtime. Lie to `find_program` because it will always be present on a Darwin host.
    "--cross-file=${writeText "darwin.ini" ''
      [binaries]
      launchctl = 'true'
    ''}"
  ]
  ++ lib.optionals enableSystemd [
    "--cross-file=${writeText "crossfile.ini" ''
      [binaries]
      systemctl = '${systemdMinimal}/bin/systemctl'
    ''}"
  ];

  postPatch = ''
    patchShebangs \
      test/data/copy_data_for_tests.py \
      meson_post_install.py

    # Cleanup of runtime references
    substituteInPlace ./dbus/dbus-sysdeps-unix.c \
      --replace-fail 'DBUS_BINDIR "/dbus-launch"' "\"$lib/bin/dbus-launch\""
    substituteInPlace ./tools/dbus-launch.c \
      --replace-fail 'DBUS_DAEMONDIR"/dbus-daemon"' '"/run/current-system/sw/bin/dbus-daemon"'
  '';

  postInstall = lib.optionalString stdenv.hostPlatform.isDarwin ''
    # For some reason, only these binaries reference the dylib by rpath instead of by an absolute install name.
    for exe in bin/dbus-daemon bin/dbus-run-session libexec/dbus-daemon-launch-helper; do
      install_name_tool "$out/$exe" \
        -change "@rpath/libdbus-1.3.dylib" "$lib/lib/libdbus-1.3.dylib"
    done
  '';

  postFixup = lib.optionalString x11Support ''
    # It's executed from $lib by absolute path
    moveToOutput bin/dbus-launch "$lib"
    ln -s "$lib/bin/dbus-launch" "$out/bin/"
  '';

  passthru = {
    dbus-launch = "${dbus.lib}/bin/dbus-launch";
  };

  meta = {
    description = "Simple interprocess messaging system";
    homepage = "https://www.freedesktop.org/wiki/Software/dbus/";
    changelog = "https://gitlab.freedesktop.org/dbus/dbus/-/blob/dbus-${finalAttrs.version}/NEWS";
    license = lib.licenses.gpl2Plus; # most is also under AFL-2.1
    platforms = lib.platforms.unix;
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "freedesktop" finalAttrs.version;
  };
})
