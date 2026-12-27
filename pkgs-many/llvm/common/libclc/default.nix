{
  lib,
  stdenv,
  version,
  runCommand,
  monorepoSrc,
  llvm,
  buildPackages,
  buildLlvmPackages,
  ninja,
  cmake,
  python3,
  release_version,
  getVersionFile,
}:
let
  # Select the spirv-llvm-translator variant matching the LLVM major version.
  # Falls back to the default variant if no matching variant exists.
  spirv-llvm-translator =
    buildPackages.spirv-llvm-translator.variants."v${lib.versions.major release_version}"
      or buildPackages.spirv-llvm-translator;

  # The build requires an unwrapped clang but wrapped clang++ thus we need to
  # split the unwrapped clang out to prevent the build from finding the
  # unwrapped clang++
  clang-only = runCommand "clang-only" { } ''
    mkdir -p "$out"/bin
    ln -s "${lib.getExe' buildLlvmPackages.clang.cc "clang"}" "$out"/bin
  '';

  # LLVM 23 builds libclc for a single target per configure, taken from
  # LLVM_DEFAULT_TARGET_TRIPLE, so configure, build and install each one.
  perTarget = lib.versionAtLeast release_version "23";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "libclc";
  inherit version;

  src = runCommand "libclc-src-${version}" { inherit (monorepoSrc) passthru; } ''
    mkdir -p "$out"
    cp -r ${monorepoSrc}/cmake "$out"
    cp -r ${monorepoSrc}/libclc "$out"
  '';

  sourceRoot = "${finalAttrs.src.name}/libclc";

  outputs = [
    "out"
    "dev"
  ];

  patches =
    # LLVM 23 no longer installs libclc.pc
    lib.optional (lib.versionOlder release_version "23") (
      getVersionFile "libclc/gnu-install-dirs.patch"
    )
    # LLVM 19 changes how host tools are looked up.
    # Need to remove NO_DEFAULT_PATH and the PATHS arguments for find_program
    # so CMake can actually find the tools in nativeBuildInputs.
    # https://github.com/llvm/llvm-project/pull/105969
    ++ lib.optional (lib.versionAtLeast release_version "19") (
      getVersionFile "libclc/use-default-paths.patch"
    );

  # cmake expects all required binaries to be in the same place, so it will not be able to find clang without the patch
  postPatch =
    lib.optionalString (lib.versionOlder release_version "19") ''
      substituteInPlace CMakeLists.txt \
        --replace-fail 'find_program( LLVM_CLANG clang PATHS ''${LLVM_TOOLS_BINARY_DIR} NO_DEFAULT_PATH )' \
                  'find_program( LLVM_CLANG clang PATHS "${buildLlvmPackages.clang.cc}/bin" NO_DEFAULT_PATH )' \
        --replace-fail 'find_program( LLVM_AS llvm-as PATHS ''${LLVM_TOOLS_BINARY_DIR} NO_DEFAULT_PATH )' \
                  'find_program( LLVM_AS llvm-as PATHS "${buildLlvmPackages.llvm}/bin" NO_DEFAULT_PATH )' \
        --replace-fail 'find_program( LLVM_LINK llvm-link PATHS ''${LLVM_TOOLS_BINARY_DIR} NO_DEFAULT_PATH )' \
                  'find_program( LLVM_LINK llvm-link PATHS "${buildLlvmPackages.llvm}/bin" NO_DEFAULT_PATH )' \
        --replace-fail 'find_program( LLVM_OPT opt PATHS ''${LLVM_TOOLS_BINARY_DIR} NO_DEFAULT_PATH )' \
                  'find_program( LLVM_OPT opt PATHS "${buildLlvmPackages.llvm}/bin" NO_DEFAULT_PATH )' \
        --replace-fail 'find_program( LLVM_SPIRV llvm-spirv PATHS ''${LLVM_TOOLS_BINARY_DIR} NO_DEFAULT_PATH )' \
                  'find_program( LLVM_SPIRV llvm-spirv PATHS "${spirv-llvm-translator}/bin" NO_DEFAULT_PATH )'
    ''
    + lib.optionalString (!stdenv.buildPlatform.canExecute stdenv.hostPlatform) (
      if (lib.versionOlder release_version "19") then
        ''
          substituteInPlace CMakeLists.txt \
            --replace-fail 'COMMAND prepare_builtins' \
                           'COMMAND ${buildLlvmPackages.libclc.dev}/bin/prepare_builtins'
        ''
      else
        ''
          substituteInPlace CMakeLists.txt \
            --replace-fail 'set( prepare_builtins_exe prepare_builtins )' \
                           'set( prepare_builtins_exe ${buildLlvmPackages.libclc.dev}/bin/prepare_builtins )'
        ''
    );

  nativeBuildInputs = [
    cmake
    cmake.configurePhaseHook
    ninja
    python3
  ]
  ++ lib.optionals (lib.versionAtLeast release_version "19") [
    clang-only
    llvm
    spirv-llvm-translator
  ];
  buildInputs = [ llvm ];

  # LLVM 23 compiles sources as a CLC language that defaults to CMAKE_C_COMPILER
  cmakeEntries = lib.optionalAttrs perTarget {
    CMAKE_CLC_COMPILER = "${clang-only}/bin/clang";
  };

  ${if perTarget then "libclcTargets" else null} = [
    "amdgcn-amd-amdhsa"
    "nvptx64-nvidia-cuda"
    "spirv32-unknown-unknown"
    "spirv64-unknown-unknown"
  ];

  ${if perTarget then "configurePhase" else null} = ''
    for target in "''${libclcTargets[@]}"; do
      (
        cmakeBuildDir="build-$target"
        cmakeFlags+=("-GNinja" "-DLLVM_DEFAULT_TARGET_TRIPLE=$target")
        cmakeConfigurePhase
      )
    done
  '';

  ${if perTarget then "buildPhase" else null} = ''
    for target in "''${libclcTargets[@]}"; do
      (cd "build-$target" && ninjaBuildPhase)
    done
  '';

  ${if perTarget then "installPhase" else null} = ''
    for target in "''${libclcTargets[@]}"; do
      (cd "build-$target" && ninjaInstallPhase)
    done
  '';

  postInstall =
    lib.optionalString (lib.versionOlder release_version "22") ''
      install -Dt $dev/bin prepare_builtins
    ''
    # Keep the pre-LLVM 23 interface that mesa consumes: SPIR-V builtins named
    # <triple>.spv in share/clc, found through libclc.pc's libexecdir.
    + lib.optionalString perTarget ''
      ln -s spirv32-unknown-unknown/libclc.spv $out/share/clc/spirv-mesa3d-.spv
      ln -s spirv64-unknown-unknown/libclc.spv $out/share/clc/spirv64-mesa3d-.spv

      mkdir -p $dev/share/pkgconfig
      cat > $dev/share/pkgconfig/libclc.pc <<EOF
      libexecdir=$out/share/clc

      Name: libclc
      Description: Library requirements of the OpenCL C programming language
      Version: ${version}
      Libs: -L\''${libexecdir}
      EOF
    '';

  passthru.ekapkgs-update.skip = true;

  meta = {
    homepage = "http://libclc.llvm.org/";
    description = "Implementation of the library requirements of the OpenCL C programming language";
    ${if lib.versionOlder release_version "22" then "mainProgram" else null} = "prepare_builtins";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
