{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  qtbase,
  qtgraphicaleffects,
  wrapQtAppsHook,
  udevCheckHook,
  versionCheckHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "projecteur";
  version = "0.10";

  src = fetchFromGitHub {
    owner = "jahnf";
    repo = "Projecteur";
    tag = "v${finalAttrs.version}";
    fetchSubmodules = false;
    hash = "sha256-F7o93rBjrDTmArTIz8RB/uGBOYE6ny/U7ppk+jEhM5A=";
  };

  buildInputs = [
    qtbase
    qtgraphicaleffects
  ];

  nativeBuildInputs = [
    cmake
    pkg-config
    wrapQtAppsHook
  ];

  cmakeEntries = {
    "CMAKE_INSTALL_PREFIX:PATH" = "${placeholder "out"}";
    PACKAGE_TARGETS = "OFF";
    CMAKE_INSTALL_UDEVRULESDIR = "${placeholder "out"}/lib/udev/rules.d";
  };

  nativeInstallCheckInputs = [
    udevCheckHook
    versionCheckHook
  ];
  versionCheckProgramArg = "--version";

  passthru.tests = {
    build = finalAttrs.finalPackage.overrideAttrs { doInstallCheck = true; };
  };

  meta = {
    description = "Linux/X11 application for the Logitech Spotlight device (and similar devices)";
    homepage = "https://github.com/jahnf/Projecteur";
    license = lib.licenses.mit;
    mainProgram = "projecteur";
    platforms = lib.platforms.linux;
  };
})
