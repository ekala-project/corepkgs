# rust-analyzer — Language server for Rust (wrapped with RUST_SRC_PATH)
{
  rustPlatform,
  runCommand,
  makeWrapper,
  callPackage,
}:

let
  unwrapped = callPackage ./unwrapped.nix { };
in
runCommand "rust-analyzer-${unwrapped.version}"
  {
    pname = "rust-analyzer";
    inherit (unwrapped) version src meta;
    nativeBuildInputs = [ makeWrapper ];
    passthru = { inherit unwrapped; };
  }
  ''
    mkdir -p $out/bin
    makeWrapper ${unwrapped}/bin/rust-analyzer $out/bin/rust-analyzer \
      --set-default RUST_SRC_PATH "${rustPlatform.rustLibSrc}"
  ''
