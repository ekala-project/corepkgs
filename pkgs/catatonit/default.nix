{
  stdenv,
  lib,
  autoreconfHook,
  fetchFromGitHub,
  glibc,
  runCommand,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "catatonit";
  version = "0.2.1";

  src = fetchFromGitHub {
    owner = "openSUSE";
    repo = "catatonit";
    tag = "v${finalAttrs.version}";
    sha256 = "sha256-sc/T4WjCPFfwUWxlBx07mQTmcOApblHygfVT824HcJM=";
  };

  nativeBuildInputs = [ autoreconfHook ];
  buildInputs = lib.optionals (!stdenv.hostPlatform.isMusl) [
    glibc
    glibc.static
  ];

  installCheckPhase = ''
    readelf -d $out/bin/catatonit | grep 'There is no dynamic section in this file.'
  '';

  passthru.tests = {
    simple = runCommand "catatonit-test" { } ''
      # catatonit prints usage info when called without proper PID 1 context
      ${finalAttrs.finalPackage}/bin/catatonit --help 2>&1 || true
      touch $out
    '';
    build = finalAttrs.finalPackage.overrideAttrs { doInstallCheck = true; };
  };

  meta = {
    description = "Container init that is so simple it's effectively brain-dead";
    homepage = "https://github.com/openSUSE/catatonit";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
    mainProgram = "catatonit";
    identifiers.cpeParts = lib.meta.cpeFullVersionWithVendor "catatonit_project" finalAttrs.version;
  };
})
