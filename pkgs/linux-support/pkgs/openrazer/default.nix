{
  lib,
  stdenv,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
  coreutils,
  kmod,
  util-linux,
  udevCheckHook,
}:

let
  # razer_mount runs from udev, whose PATH has no modprobe.
  razerMountPath = lib.makeBinPath [
    coreutils
    kmod
    util-linux
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "openrazer";
  version = "3.12.5-unstable-2026-11-28";

  src = fetchFromGitHub {
    owner = "openrazer";
    repo = "openrazer";
    rev = "dac0e0ed67b8d66cc0f9edd9e2e3dd37230b1f84";
    hash = "sha256-xYqgXsigvqp8LVDu3TOs0uuR66xpSHEHwpTo5Ma/Smg=";
  };

  setSourceRoot = ''
    export sourceRoot=$(pwd)/${finalAttrs.src.name}
  '';

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(sourceRoot)/driver"
  ];

  buildFlags = [ "modules" ];
  installFlags = [
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=kernel/drivers/hid"
  ];
  installTargets = [ "modules_install" ];

  # The udev rule hands Razer devices to razer_mount, which loads the matching
  # module, rebinds the device from hid-generic and gives the sysfs nodes to
  # the openrazer group the daemon runs as.
  postInstall = ''
    install -Dm644 install_files/udev/99-razer.rules -t $out/lib/udev/rules.d
    install -Dm755 install_files/udev/razer_mount -t $out/lib/udev

    substituteInPlace $out/lib/udev/rules.d/99-razer.rules \
      --replace-fail 'RUN+="razer_mount ' "RUN+=\"$out/lib/udev/razer_mount " \
      --replace-fail plugdev openrazer
    substituteInPlace $out/lib/udev/razer_mount \
      --replace-fail "PATH='/sbin:/bin:/usr/sbin:/usr/bin'" "PATH='${razerMountPath}'" \
      --replace-fail /usr/bin/logger ${lib.getExe' util-linux "logger"} \
      --replace-fail plugdev openrazer
  '';

  nativeInstallCheckInputs = [ udevCheckHook ];

  passthru.tests = {
    build = finalAttrs.finalPackage.overrideAttrs { doInstallCheck = true; };
  };

  meta = {
    description = "Kernel drivers for Razer keyboards, mice, headsets and accessories";
    homepage = "https://openrazer.github.io/";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
    broken = kernel.kernelOlder "4.19";
  };
})
