{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "lego";
  version = "5.10.3";

  src = fetchFromGitHub {
    owner = "go-acme";
    repo = "lego";
    tag = "v${finalAttrs.version}";
    hash = "sha256-d5CDcDhod6bsLQ6y1uJieofykIW80Vw4C4HQTLuDwuM=";
  };

  vendorHash = "sha256-evPAUP/xSxXF7lQjCI6JboYGyA+bNVqcARdnrkwUX1g=";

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
