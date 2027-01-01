{
  stdenv,
  lib,
  fetchurl,
  autoreconfHook,
  openssl,
  perl,
  libcap,
  pps-tools,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ntp";
  version = "4.2.8p18";

  src = fetchurl {
    url = "https://archive.ntp.org/ntp4/ntp-${lib.versions.majorMinor finalAttrs.version}/ntp-${finalAttrs.version}.tar.gz";
    hash = "sha256-z4TF8/saKVKElCYk2CP/+mNBROCWz8T5lprJjvX0aOU=";
  };

  # fix for gcc-14 compile failure
  postPatch = ''
    substituteInPlace sntp/m4/openldap-thread-check.m4 \
      --replace-fail "pthread_detach(NULL)" "pthread_detach(pthread_self())"
  '';

  configureFlags = [
    "--sysconfdir=/etc"
    "--localstatedir=/var"
    "--with-openssl-libdir=${lib.getLib openssl}/lib"
    "--with-openssl-incdir=${openssl.dev}/include"
    "--enable-ignore-dns-errors"
    "--with-yielding-select=yes"
    "--disable-local-libevent"
  ]
  ++ lib.optional stdenv.hostPlatform.isLinux "--enable-linuxcaps";

  # sntp's configure never checks for memchr, so l_stdlib.h declares a
  # fallback prototype that clashes with glibc 2.44's const-generic macro
  env.NIX_CFLAGS_COMPILE = "-DHAVE_MEMCHR=1";

  nativeBuildInputs = [ autoreconfHook ];

  buildInputs = [
    openssl
    perl
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libcap
    pps-tools
  ];

  postInstall = ''
    rm -rf $out/share/doc
  '';

  meta = {
    homepage = "https://www.ntp.org/";
    description = "Implementation of the Network Time Protocol";
    license = lib.licenses.AND [
      lib.licenses.ntp
      lib.licenses.bsd2
    ];
    platforms = lib.platforms.unix;
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "ntp" finalAttrs.version;
  };
})
