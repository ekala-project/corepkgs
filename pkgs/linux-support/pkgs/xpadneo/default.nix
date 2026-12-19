{
  lib,
  stdenv,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "xpadneo";
  version = "0.10.5";

  src = fetchFromGitHub {
    owner = "atar-axis";
    repo = "xpadneo";
    tag = "v${finalAttrs.version}";
    hash = "sha256-kquHB82LjfbXCZDlxyA61uDmyjecC2ZqZjxK/k32110=";
  };

  setSourceRoot = ''
    export sourceRoot=$(pwd)/${finalAttrs.src.name}/hid-xpadneo/src
  '';

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    "M=$(sourceRoot)"
    # Matches the VERSION file upstream's own build passes in.
    "VERSION=${finalAttrs.src.tag}"
  ];

  buildFlags = [ "modules" ];
  installFlags = [
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=kernel/drivers/hid"
  ];
  installTargets = [ "modules_install" ];

  # The udev rules hide the controller's hidraw node from Steam and rebind it
  # from hid-generic to xpadneo on connect; the modprobe aliases load xpadneo
  # for it. Install them for services.udev.packages and modprobe.d consumers.
  postInstall = ''
    install -Dm644 -t $out/lib/udev/rules.d ../etc-udev-rules.d/*.rules
    install -Dm644 -t $out/lib/modprobe.d ../etc-modprobe.d/xpadneo.conf
  '';

  meta = {
    description = "Advanced Linux driver for Xbox One wireless controllers";
    homepage = "https://atar-axis.github.io/xpadneo";
    changelog = "https://github.com/atar-axis/xpadneo/releases/tag/${finalAttrs.src.tag}";
    license = with lib.licenses; [
      gpl2Only
      gpl3Plus
    ];
    platforms = lib.platforms.linux;
  };
})
