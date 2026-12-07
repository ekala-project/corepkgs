{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "lego";
  version = "5.9.0";

  src = fetchFromGitHub {
    owner = "go-acme";
    repo = "lego";
    tag = "v${finalAttrs.version}";
    hash = "sha256-v8NEko0+xREEpXX00wbI+fVvXJfzkuZUvblJJp/vpYg=";
  };

  vendorHash = "sha256-a4ZFphrwoRaNpLfFnJa/ptsCFBUfwHLiSgOUC7oloY0=";

  subPackages = [ "." ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}"
  ];

  meta = {
    description = "Let's Encrypt client and ACME library written in Go";
    homepage = "https://go-acme.github.io/lego/";
    license = lib.licenses.mit;
    mainProgram = "lego";
    platforms = lib.platforms.all;
  };
})
