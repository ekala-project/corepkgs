{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  cargo-nextest,
  testers,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cargo-nextest";
  version = "0.131.0";

  src = fetchFromGitHub {
    owner = "nextest-rs";
    repo = "nextest";
    tag = "nextest-runner-${finalAttrs.version}";
    hash = "sha256-PxLnSE/PyDoECJYW8S5KbtuoRakjmABaFTks3mDp3s8=";
  };

  # FIXME: we don't support dtrace probe generation on macOS until we have a dtrace build: https://github.com/NixOS/nixpkgs/pull/392918
  patches = lib.optionals stdenv.hostPlatform.isDarwin [
    ./no-dtrace-macos.patch
  ];

  cargoHash = "sha256-pys9SOcEK4YSawZTucxOhvyvxIK2br7VkVmDBwCsRo4=";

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
    updateScript = nix-update-script { };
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
