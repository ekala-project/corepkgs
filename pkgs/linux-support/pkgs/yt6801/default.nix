{
  lib,
  stdenv,
  fetchurl,
  unzip,
  kernel,
  kernelModuleMakeFlags,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "yt6801";
  version = "1.0.34";

  # Motorcomm only serves the driver from an unversioned endpoint
  # (https://www.motor-comm.com/Cn/Skippower/downloadFile.html?id=1817) that
  # always returns the newest release, and its older dated upload paths are
  # gone. This is a byte-identical copy of the vendor's
  # yt6801-linux-driver-1.0.34.zip, pinned by commit.
  src = fetchurl {
    url = "https://raw.githubusercontent.com/kubernetes-loong64/yt6801/07ef7a613ca669aa9fce0af7d223b10d82489eee/${finalAttrs.version}/yt6801-linux-driver-${finalAttrs.version}.zip";
    hash = "sha256-h35pU/xutHIyp05HsNrzPeDn+emjldO8ENUA08QVCvg=";
  };

  # The zip wraps a flat source tarball.
  unpackPhase = ''
    unzip -q "$src" "yt6801-${finalAttrs.version}.tar.gz"
    mkdir source
    tar -xzf "yt6801-${finalAttrs.version}.tar.gz" -C source
    export sourceRoot="$PWD/source"
  '';

  patches = [ ./remove-private-ioctl.patch ];

  postPatch = ''
    rm fuxi-gmac-ioctl.c
  '';

  nativeBuildInputs = kernel.moduleBuildDependencies ++ [ unzip ];

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(sourceRoot)"
  ];

  buildFlags = [ "modules" ];
  installFlags = [
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=kernel/drivers/net/ethernet/motorcomm"
  ];
  installTargets = [ "modules_install" ];

  meta = {
    homepage = "https://www.motor-comm.com/product/ethernet-control-chip";
    description = "Kernel module for the Motorcomm YT6801 Gigabit PCIe Ethernet controller";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
})
