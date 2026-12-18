{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "spirv-headers";
  version = "1.4.370.0";

  src = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Headers";
    tag = "vulkan-sdk-${finalAttrs.version}";
    hash = "sha256-AH5QBePLpAaGarK1U8asI/MNkiNeNeJLb+0SEQVGvmE=";
  };

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
  ];

  passthru.ekapkgs-update = {
    # Releases are the Vulkan SDK tags. Other tags (`v2026.08.0`,
    # `v1.202609.0`, `sdk-1.3.*`) use unrelated schemes and are not newer.
    version-regex = "^vulkan-sdk-(.+)$";
  };

  meta = {
    description = "Machine-readable components of the Khronos SPIR-V Registry";
    homepage = "https://github.com/KhronosGroup/SPIRV-Headers";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
