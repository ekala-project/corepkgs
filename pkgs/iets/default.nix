{
  lib,
  rustPlatform,
  fetchFromGitHub,
  git,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "iets";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "numtide";
    repo = "iets";
    tag = "v${finalAttrs.version}";
    hash = "sha256-FI3c+i5BoDun5RAau5B2UBN7LSO9jfOPNPmHcq51Tio=";
    # fixture .drv files contain nix store paths that break CA derivation resolution
    postFetch = ''
      rm -rf $out/tests/fixtures/drv
    '';
  };

  cargoHash = "sha256-UpmGExUrAiQPfAgrzXrGkf3ZXT3gIpnOVCpkdQAa8qs=";

  # source::scm::git::tests runs `git init`/`git add` in a temp repository
  nativeCheckInputs = [ git ];

  # these tests read tests/fixtures/drv, which postFetch removes (see above)
  checkFlags = map (t: "--skip=store::drv::tests::${t}") [
    "fixed_output_from_scratch"
    "fixtures_drv_path_matches_store_path"
    "fixtures_output_paths_recompute"
    "fixtures_roundtrip_byte_exact"
    "input_addressed_multi_output_from_scratch"
    "input_drvs_hash_modulo_from_scratch"
    "masked_unparse_blanks_output_paths_and_env"
    "the_escaped_tail_unparses_as_a_full_unparse"
  ];

  meta = {
    description = "Fast Nix evaluator and remote-build client in Rust";
    homepage = "https://github.com/numtide/iets";
    license = lib.licenses.lgpl21Only;
    mainProgram = "iets";
    platforms = lib.platforms.linux;
  };
})
