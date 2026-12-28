{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libucontext";
  version = "1.5";

  src = fetchFromGitHub {
    owner = "kaniini";
    repo = "libucontext";
    tag = "libucontext-${finalAttrs.version}";
    hash = "sha256-asT0pV3s4L4zB2qtDJ+2XYxEP6agIEo1LtCuFeOjpRA=";
  };

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    ninja
  ];

  # The Makefile assembles with -Wa,--noexecstack but meson.build does not.
  # Without it static consumers get PT_GNU_STACK=RWE.
  # https://github.com/kaniini/libucontext/issues/83
  env.NIX_CFLAGS_COMPILE = "-Wa,--noexecstack";

  meta = {
    description = "ucontext implementation featuring glibc-compatible ABI";
    homepage = "https://github.com/kaniini/libucontext";
    license = lib.licenses.isc;
    platforms = lib.platforms.linux;
  };
})
