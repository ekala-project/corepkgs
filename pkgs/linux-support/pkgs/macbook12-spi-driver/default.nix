{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch,
  kernel,
  kernelModuleMakeFlags,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "macbook12-spi-driver";
  version = "0-unstable-2024-06-02";

  src = fetchFromGitHub {
    owner = "marc-git";
    repo = "macbook12-spi-driver";
    rev = "807b65b6d9d7c29bd7ff633fbb80596a343e9eb9";
    hash = "sha256-MRB4GgBh4qvzrq8sdGpNhSJ3/rVUQcS+kKLkT6QBhV0=";
  };

  patches = [
    # linux/unaligned.h, noop_llseek, void platform_driver.remove(),
    # const report_fixup() return, no acpi_driver.owner (6.12+)
    (fetchpatch {
      name = "fix-build-against-modern-kernels.patch";
      url = "https://github.com/Crambeary/macbook12-spi-driver/commit/539d4e7f954a8369fa9bcf705309d4fe0082427d.patch";
      hash = "sha256-9TqmgbY+SZpTxCJ1jwexQBKys+2x83HC5evU5Fg83gc=";
    })
  ];

  setSourceRoot = ''
    export sourceRoot=$(pwd)/${finalAttrs.src.name}
  '';

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(sourceRoot)"
  ];

  buildFlags = [ "modules" ];
  installFlags = [ "INSTALL_MOD_PATH=${placeholder "out"}" ];
  installTargets = [ "modules_install" ];

  meta = {
    description = "Drivers for the SPI keyboard/touchpad, Touch Bar and ambient light sensor of 2015-2018 MacBooks";
    homepage = "https://github.com/marc-git/macbook12-spi-driver";
    license = lib.licenses.gpl2Only;
    platforms = [ "x86_64-linux" ];
    # The modern-kernel patch switches to the 6.12+ driver callback signatures.
    broken = kernel.kernelOlder "6.12";
  };
})
