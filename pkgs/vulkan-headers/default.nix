{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "vulkan-headers";
  version = "1.4.370";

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
    hash = "sha256-TSuaPO0mOFKH3CsXvLXvQLEL9bK8yF5yy3RRyqdnS6E=";
  };

  meta = {
    description = "Vulkan Header files and API registry";
    homepage = "https://www.lunarg.com";
    platforms = lib.platforms.unix;
    license = lib.licenses.asl20;
  };
})
