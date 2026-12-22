{
  lib,
  rustPlatform,
  fetchFromGitHub,
  protobuf,
  pkg-config,
  makeWrapper,
  fuse,
  sqlite,
  zstd,
  rust-jemalloc-sys,
  nix,
  iets,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ekapkgs-cli";
  version = "0.1.0-unstable-2026-12-22";

  src = fetchFromGitHub {
    owner = "ekala-project";
    repo = "ekapkgs-cli";
    rev = "713eb0efab93dadad67f908be50b2348c75f6cb3";
    hash = "sha256-+c1z6VyYnphjjZD0YgmUGu7+EdQ6yCwAiRKXh1mLODA=";
  };

  cargoHash = "sha256-7w8rsL1k+CBYCpGvEAKdhLq18GoCu7EzQobclPHgKGs=";

  cargoBuildFlags = [
    "-p"
    "ekapkgs"
    "-p"
    "ekapkgs-serve"
  ];
  cargoTestFlags = finalAttrs.cargoBuildFlags;

  nativeBuildInputs = [
    protobuf
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    fuse
    sqlite
    zstd
    # TODO(corepkgs): Port aws-lc; aws-lc-sys builds its bundled copy until then
    # Link the system jemalloc instead of building the vendored copy. Its
    # setup hook sets JEMALLOC_OVERRIDE, which the cargo setup hook otherwise
    # points at a sentinel path that fails the build. Unprefixed to match
    # tikv-jemallocator's unprefixed_malloc_on_supported_platforms.
    (rust-jemalloc-sys.override { unprefixed = true; })
  ];

  # iets evaluates the commands it implements and hands the rest to the
  # `nix` next to it on PATH.
  postFixup = ''
    wrapProgram $out/bin/ekapkgs \
      --prefix PATH : ${
        lib.makeBinPath [
          nix
          iets
        ]
      }
    wrapProgram $out/bin/ekapkgs-serve \
      --prefix PATH : ${lib.makeBinPath [ nix ]}
  '';

  meta = {
    description = "Nix CLI wrapper and binary cache server with a negotiated cache protocol";
    homepage = "https://github.com/ekala-project/ekapkgs-cli";
    license = with lib.licenses; [
      mit
      asl20
    ];
    platforms = lib.platforms.linux;
    mainProgram = "ekapkgs";
  };
})
