{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  cargo-nextest,
  testers,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cargo-nextest";
  version = "0.132.0";

  src = fetchFromGitHub {
    owner = "nextest-rs";
    repo = "nextest";
    tag = "nextest-runner-${finalAttrs.version}";
    hash = "sha256-qA1VvH5w1kpnYs9xn7mSqmisIhvD4sX1z2yZ7cEJ5oI=";
  };

  # FIXME: we don't support dtrace probe generation on macOS until we have a dtrace build: https://github.com/NixOS/nixpkgs/pull/392918
  patches = lib.optionals stdenv.hostPlatform.isDarwin [
    ./no-dtrace-macos.patch
  ];

  cargoHash = "sha256-1wdn+BUB1o064k1Xoop+1NnvJepMwOmB35ECWtBentM=";

  cargoBuildFlags = [
    "-p"
    "cargo-nextest"
  ];
  cargoTestFlags = [
    "-p"
    "cargo-nextest"
  ];

  passthru = {
    tests.version = testers.testVersion {
      package = cargo-nextest;
      command = "cargo-nextest nextest --version";
    };
  };

  meta = {
    description = "Next-generation test runner for Rust projects";
    mainProgram = "cargo-nextest";
    homepage = "https://github.com/nextest-rs/nextest";
    changelog = "https://nexte.st/CHANGELOG.html";
    license = with lib.licenses; [
      mit
      asl20
    ];
    platforms = lib.platforms.all;
  };
})
