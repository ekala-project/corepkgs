{
  lib,
  rustPlatform,
  fetchFromGitHub,
  git,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "iets";
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "numtide";
    repo = "iets";
    tag = "v${finalAttrs.version}";
    hash = "sha256-iImjAY3ffQZMo1fEDcJLYwIgRYAngSE9/LDmCjB96Ms=";
    # fixture .drv files contain nix store paths that break CA derivation resolution
    postFetch = ''
      rm -rf $out/tests/fixtures/drv
    '';
  };

  cargoHash = "sha256-mlTAAo/BuV1VcItkUCpkQc5ED/rwUGK4wH7Lvps/aZo=";

  # source::scm::git::tests runs `git init`/`git add` in a temp repository
  nativeCheckInputs = [ git ];

  meta = {
    description = "Fast Nix evaluator and remote-build client in Rust";
    homepage = "https://github.com/numtide/iets";
    license = lib.licenses.lgpl21Only;
    mainProgram = "iets";
    platforms = lib.platforms.linux;
  };
})
