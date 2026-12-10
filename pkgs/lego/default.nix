{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "lego";
  version = "5.10.0";

  src = fetchFromGitHub {
    owner = "go-acme";
    repo = "lego";
    tag = "v${finalAttrs.version}";
    hash = "sha256-NzDHicsElyyK0T2gGEl861Rx5ugsr6rSYz8m65wqF4U=";
  };

  vendorHash = "sha256-WcIYPwadoEkpwY7uruAm7Pv/8+/2mmuL301pooJfQfg=";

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
