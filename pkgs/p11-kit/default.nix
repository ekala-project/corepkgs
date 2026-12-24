{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  libtasn1,
  libxslt,
  docbook-xsl-nons,
  docbook-xml-dtd,
  gettext,
  libffi,
  libintl,
  gnutls,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "p11-kit";
  version = "0.26.5";

  src = fetchFromGitHub {
    owner = "p11-glue";
    repo = "p11-kit";
    tag = finalAttrs.version;
    hash = "sha256-KfMdSxCYnAFns6z1G+PMwRsGJjduQROxwYH1lj61SB0=";
    fetchSubmodules = true;
  };

  outputs = [
    "out"
    "bin"
    "dev"
  ];

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    ninja
    pkg-config
    libtasn1 # asn1Parser
    libxslt # xsltproc
    docbook-xsl-nons
    docbook-xml-dtd.v4_3
    gettext
  ];

  buildInputs = [
    libffi
    libtasn1
    libintl
  ];

  mesonFlags = [
    "--sysconfdir=/etc"
  ];

  mesonEntries = {
    man = true;
    bashcompdir = "${placeholder "bin"}/share/bash-completion/completions";
    trust_paths = lib.concatStringsSep ":" [
      "/etc/ssl/trust-source" # p11-kit trust source
      "/etc/ssl/certs/ca-certificates.crt" # NixOS + Debian/Ubuntu/Arch/Gentoo...
      "/etc/pki/tls/certs/ca-bundle.crt" # Fedora/CentOS
      "/var/lib/ca-certificates/ca-bundle.pem" # openSUSE
      "/etc/ssl/cert.pem" # Darwin/macOS
    ];
  };

  mesonFeatures = {
    systemd = false;
  };

  postPatch = ''
    # Install sample config files to $out/etc even though they will be loaded from /etc.
    substituteInPlace p11-kit/meson.build \
      --replace 'install_dir: prefix / p11_system_config' "install_dir: '$out/etc/pkcs11'"
  '';

  preCheck = ''
    # Tests run in fakeroot for non-root users (with Nix single-user install)
    if [ "$(id -u)" != "0" ]; then
      export FAKED_MODE=1
    fi
  '';

  passthru.tests = {
    inherit gnutls;
  }
  // lib.optionalAttrs (stdenv.buildPlatform.canExecute stdenv.hostPlatform) {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "Library for loading and sharing PKCS#11 modules";
    longDescription = ''
      Provides a way to load and enumerate PKCS#11 modules.
      Provides a standard configuration setup for installing
      PKCS#11 modules in such a way that they're discoverable.
    '';
    homepage = "https://p11-glue.github.io/p11-glue/p11-kit.html";
    changelog = [
      "https://github.com/p11-glue/p11-kit/raw/${finalAttrs.version}/NEWS"
      "https://github.com/p11-glue/p11-kit/releases/tag/${finalAttrs.version}"
    ];
    platforms = lib.platforms.all;
    badPlatforms = [
      # https://github.com/p11-glue/p11-kit/issues/355#issuecomment-778777141
      lib.systems.inspect.platformPatterns.isStatic
    ];
    license = lib.licenses.bsd3;
    mainProgram = "p11-kit";
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "p11-kit_project" finalAttrs.version;
  };
})
