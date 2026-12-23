{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "vulkan-headers";
  version = "1.4.372";

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    ninja
  ];

  cmakeEntries = lib.optionalAttrs stdenv.hostPlatform.isDarwin {
    VULKAN_HEADERS_ENABLE_MODULE = "OFF";
  };

  src = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "Vulkan-Headers";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UNo7AX29f10d9tMX+02M5oh2BZzrwrHKGRnmBbVDjf0=";
  };

  meta = {
    description = "Vulkan Header files and API registry";
    homepage = "https://www.lunarg.com";
    platforms = lib.platforms.unix;
    license = lib.licenses.asl20;
  };
})
