{
  lib,
  stdenv,
  fetchurl,
  bash,
  dri-pkgconfig-stub,
  font-util,
  libdrm,
  libepoxy,
  libGL,
  libGLU,
  libgbm,
  libtirpc,
  libunwind,
  libx11,
  libxau,
  libxaw,
  libxcb,
  libxcvt,
  libxdmcp,
  libxext,
  libxfixes,
  libxfont_2,
  libxkbfile,
  libxmu,
  libxpm,
  libxrender,
  libdecor,
  libxshmfence,
  libxt,
  mesa-gl-headers,
  meson,
  ninja,
  openssl,
  pixman,
  pkg-config,
  systemd,
  wayland,
  wayland-protocols,
  wayland-scanner,
  xkbcomp,
  xkeyboard-config,
  xorgproto,
  xtrans,
  zlib,
  defaultFontPath ? "",
  # LLVM's libunwind conflicts and does not provide the right symbols.
  withLibunwind ? !(stdenv.hostPlatform.useLLVM or false),
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "xwayland";
  version = "24.1.15";

  src = fetchurl {
    url = "mirror://xorg/individual/xserver/xwayland-${finalAttrs.version}.tar.xz";
    hash = "sha256-cxG0vNoiz8GcuZaA6xw1z8HqiFmBMQY58EKf4pSMEi4=";
  };

  postPatch = ''
    substituteInPlace os/utils.c \
      --replace-fail '/bin/sh' '${lib.getExe' bash "sh"}'
  '';

  depsBuildBuild = [ pkg-config ];

  nativeBuildInputs = [
    meson
    meson.configurePhaseHook
    ninja
    pkg-config
    wayland-scanner
  ];

  buildInputs = [
    dri-pkgconfig-stub
    font-util
    libdrm
    libepoxy
    libGL
    libGLU
    libgbm
    libtirpc
    libx11
    libxau
    libxaw
    libxcb
    libxcvt
    libxdmcp
    libxext
    libxfixes
    libxfont_2
    libxkbfile
    libxmu
    libxpm
    libxrender
    libxshmfence
    libxt
    mesa-gl-headers
    openssl
    pixman
    systemd
    wayland
    wayland-protocols
    xkbcomp
    xorgproto
    xtrans
    zlib
    libdecor
    # TODO(corepkgs): port egl-wayland for the EGLStream backend
    # TODO(corepkgs): port libei for XTEST input emulation
  ]
  ++ lib.optionals withLibunwind [
    libunwind
  ];

  mesonEntries = {
    xcsecurity = true;
    default_font_path = defaultFontPath;
    xkb_bin_dir = "${xkbcomp}/bin";
    xkb_dir = "${xkeyboard-config}/share/X11/xkb";
    xkb_output_dir = "${placeholder "out"}/share/X11/xkb/compiled";
    libunwind = withLibunwind;
  };

  meta = {
    description = "X server for interfacing X11 apps with the Wayland protocol";
    homepage = "https://gitlab.freedesktop.org/xorg/xserver";
    license = lib.licenses.mit;
    mainProgram = "Xwayland";
    platforms = lib.platforms.linux;
  };
})
