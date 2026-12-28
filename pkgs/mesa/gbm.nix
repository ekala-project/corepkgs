{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitLab,
  libglvnd,
  bison,
  flex,
  meson,
  pkg-config,
  ninja,
  python3Packages,
  libdrm,
}:

let
  common = import ./common.nix { inherit lib fetchFromGitLab; };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "mesa-libgbm";

  # We don't use the versions from common.nix, because libgbm is a world rebuild,
  # so the updates need to happen separately on staging.
  version = "26.1.3";

  outputs = [
    "out"
    "include"
  ];

  src = fetchurl {
    url = "https://archive.mesa3d.org/mesa-${finalAttrs.version}.tar.xz";
    hash = "sha256-dyUATnJLNMbU+69cSPxsYiOqnydB1td4LGmbBJNW/EU=";
  };

  mesonAutoFeatures = "disabled";

  mesonEntries = {
    gbm-backends-path = "${libglvnd.driverLink}/lib/gbm";

    platforms = "";
    gallium-drivers = "";
    vulkan-drivers = "";
    vulkan-layers = "";
  };

  mesonFeatures = {
    gbm = true;
    egl = false;
    glx = false;
    zlib = false;
  };

  mesonFlags = [
    "--sysconfdir=/etc"
  ];

  propagatedBuildInputs = [ libdrm ];

  nativeBuildInputs = [
    bison
    flex
    meson
    meson.configurePhaseHook
    pkg-config
    ninja
    python3Packages.packaging
    python3Packages.python
    python3Packages.mako
    python3Packages.pyyaml
  ];

  inherit (common) meta;
})
