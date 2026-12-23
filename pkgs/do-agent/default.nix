{
  lib,
  buildGoModule,
  fetchFromGitHub,
  versionCheckHook,
}:

buildGoModule (finalAttrs: {
  pname = "do-agent";
  version = "3.18.17";

  src = fetchFromGitHub {
    owner = "digitalocean";
    repo = "do-agent";
    tag = finalAttrs.version;
    hash = "sha256-P+AirJUMmCIitsHyGbAD8KK4ab/Vk7c8xZG1FhgUDPE=";
  };

  vendorHash = null;

  # Only a patch release ahead of the Go in core-pkgs.
  postPatch = ''
    substituteInPlace go.mod --replace-fail 'go 1.27.3' 'go 1.27.1'
  '';

  ldflags = [
    "-X main.version=${finalAttrs.version}"
  ];

  # Tests need network access and droplet metadata.
  doCheck = false;

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "DigitalOcean droplet system metrics agent";
    longDescription = ''
      do-agent is a program provided by DigitalOcean that collects system
      metrics from a DigitalOcean Droplet (on which the program runs) and sends
      them to DigitalOcean to provide resource usage graphs and alerting.
    '';
    homepage = "https://github.com/digitalocean/do-agent";
    license = lib.licenses.asl20;
    mainProgram = "do-agent";
    platforms = lib.platforms.linux;
  };
})
