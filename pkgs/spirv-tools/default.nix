{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  python3,
  spirv-headers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "spirv-tools";
  version = "1.4.363.0";

  src = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Tools";
    tag = "vulkan-sdk-${finalAttrs.version}";
    hash = "sha256-EYMtZe3gcskWKgJ1VTS89poc/RyuzmcnJiOys5qfrwU=";
  };

  patches = [
    # https://github.com/KhronosGroup/SPIRV-Tools/pull/6483
    ./0001-Fix-generated-pkg-config-modules-with-absolute-insta.patch
  ]
  # The cmake options are sufficient for turning on static building, but not
  # for disabling shared building, just trim the shared lib from the CMake
  # description
  ++ lib.optional stdenv.hostPlatform.isStatic ./no-shared-libs.patch;

  outputs = [
    "out"
    "lib"
    "dev"
  ];

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    python3
  ];

  # Work around gcc 14.3.0 ICE (segfault in ggc_set_mark during template
  # instantiation of unique_ptr) by reducing optimization level
  env.NIX_CFLAGS_COMPILE = "-O1";

  cmakeEntries = {
    "SPIRV-Headers_SOURCE_DIR" = "${spirv-headers}";
    # Avoid blanket -Werror to evade build failures on less
    # tested compilers.
    SPIRV_WERROR = "OFF";
  };

  # SPIRV-Tools needs the SPIRV-Headers revision it was released with
  # (`spirv_headers_revision` in its DEPS), so both are updated together.
  passthru.ekapkgs-update.parent = "spirv-headers";

  meta = {
    description = "SPIR-V Tools project provides an API and commands for processing SPIR-V modules";
    homepage = "https://github.com/KhronosGroup/SPIRV-Tools";
    license = lib.licenses.asl20;
    platforms = with lib.platforms; unix ++ windows;
  };
})
