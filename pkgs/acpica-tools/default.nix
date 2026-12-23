{
  lib,
  stdenv,
  fetchFromGitHub,
  bison,
  flex,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "acpica-tools";
  version = "20261217";

  src = fetchFromGitHub {
    owner = "acpica";
    repo = "acpica";
    tag = finalAttrs.version;
    hash = "sha256-3JTOZwiaFILArdml1d4AT2SLDMcNAxT3yRQtLhV3Ap4=";
  };

  nativeBuildInputs = [
    bison
    flex
  ];

  buildFlags = [
    "acpibin"
    "acpidump"
    "acpiexamples"
    "acpiexec"
    "acpihelp"
    "acpisrc"
    "acpixtract"
    "iasl"
  ];

  env = {
    NIX_CFLAGS_COMPILE = toString [
      "-O3"
    ];

    # i686 builds fail with hardening enabled (due to -Wformat-overflow). Disable
    # -Werror altogether to make this derivation less fragile to toolchain
    # updates.
    NOWERROR = "TRUE";

    # We can handle stripping ourselves.
    # Unless we are on Darwin. Upstream makefiles degrade coreutils install to cp if _APPLE is detected.
    INSTALLFLAGS = lib.optionals (!stdenv.hostPlatform.isDarwin) "-m 555";
  };

  installFlags = [ "PREFIX=${placeholder "out"}" ];

  meta = {
    homepage = "https://www.acpica.org/";
    description = "ACPICA Tools";
    license = with lib.licenses; [
      iasl
      gpl2Only
      bsd3
    ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    identifiers.cpeParts = {
      vendor = "intel";
      product = "acpi_component_architecture";
    };
  };
})
