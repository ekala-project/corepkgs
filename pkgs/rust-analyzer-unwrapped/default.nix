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
  version = "2026-11-30";

  cargoHash = "sha256-g8f03wFX0mO3viuk/9E1VzsY9MqhtXkFlx5kvJZdxcU=";

  src = fetchFromGitHub {
    owner = "rust-lang";
    repo = "rust-analyzer";
    tag = finalAttrs.version;
    hash = "sha256-KE1qmB81n6AhfKj6s+ARLYb2W51zkoe9eNCqB/orgso=";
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
