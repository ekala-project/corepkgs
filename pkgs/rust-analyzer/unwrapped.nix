# rust-analyzer — Language server for Rust (unwrapped)
{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  cmake,
  libiconv,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rust-analyzer-unwrapped";
  version = "2026-12-14";

  cargoHash = "sha256-dlKrCvX0BVwY0LonYoKQVJf7p0BCHLdQdOsmIpdeahU=";

  src = fetchFromGitHub {
    owner = "rust-lang";
    repo = "rust-analyzer";
    tag = finalAttrs.version;
    hash = "sha256-qQ9AgsSQTbAjZoMswLVI6NJkX8BhGL7+cxvUCBKeKvg=";
  };

  cargoBuildFlags = [
    "--bin"
    "rust-analyzer"
    "--bin"
    "rust-analyzer-proc-macro-srv"
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isDarwin [
    libiconv
  ];

  # Tests require rustfmt +stable toolchain and real Rust sysroot
  dontCargoCheck = true;

  env.CFG_RELEASE = finalAttrs.version;

  meta = {
    description = "Language server for the Rust language";
    homepage = "https://rust-analyzer.github.io";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "rust-analyzer";
    platforms = lib.platforms.all;
  };
})
