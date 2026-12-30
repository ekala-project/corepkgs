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
  version = "2026-12-28";

  cargoHash = "sha256-UBJ9hmIRBAl7o7eS05x1GDvKZ6u2hAIcmVJIePYyxD4=";

  src = fetchFromGitHub {
    owner = "rust-lang";
    repo = "rust-analyzer";
    tag = finalAttrs.version;
    hash = "sha256-q/tzVdThSqY/Y/EtNFduCMGMtP0Oeq9SF2UPrvR9PGA=";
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
