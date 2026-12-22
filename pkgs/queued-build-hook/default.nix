{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "queued-build-hook";
  version = "0-unstable-2026-07-30";

  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "queued-build-hook";
    rev = "0e7b194d7e7a7155c9fb6c37b36f3300c91d5194";
    hash = "sha256-alKEIVRdYSK6vSSlm3qmjp91C+s9LQApDbb+1yQ9PuU=";
  };

  # No module dependencies outside the standard library.
  vendorHash = null;

  ldflags = [
    "-s"
    "-w"
  ];

  meta = {
    description = "Queue and retry Nix post-build-hook";
    homepage = "https://github.com/nix-community/queued-build-hook";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "queued-build-hook";
  };
})
