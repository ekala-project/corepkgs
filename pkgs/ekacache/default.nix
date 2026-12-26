{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  zstd,
  callPackage,
}:

let
  # argv[0] selects ec's mode, so each mode and each compiler name ec
  # recognises gets a symlink back to bin/ec under libexec/ekacache.
  modes = [
    "cache"
    "slot"
    "rustcwrap"
    "gocacheprog"
    "reloc-fixup"
    "nix-store"
  ];
  compilers = [
    "cc"
    "c++"
    "gcc"
    "g++"
    "clang"
    "clang++"
    "gfortran"
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ekacache";
  version = "0.2.0-unstable-2026-12-25";

  src = fetchFromGitHub {
    owner = "ekala-project";
    repo = "ekacache";
    rev = "efc3ae43643117e345dcd3a5008800797c20f40a";
    hash = "sha256-qa9gVW7gAv3QIjQdP4kS2lnKIjkmFaVIByUA4wSQT58=";
  };

  cargoHash = "sha256-yVSR0fyxKnkjqlweNGXXAbsHLQXY8jym8WtRwl2F1W4=";

  outputs = [
    "out"
    "ekacached"
  ];

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ zstd ];

  # ec only serves files under this store and derives its default socket,
  # /nix/var/nix/ekacache/socket, from it. It is fixed at build time.
  env.EKACACHE_STORE_DIR = builtins.storeDir;

  cargoBuildFlags = [
    "-p"
    "ekacache"
    "-p"
    "ekacached"
  ];

  postInstall = ''
    moveToOutput bin/ecd "$ekacached"
    mkdir -p "$out/libexec/ekacache"
    for name in ${lib.escapeShellArgs (modes ++ compilers)}; do
      ln -s ../../bin/ec "$out/libexec/ekacache/$name"
    done
  '';

  passthru = {
    inherit modes compilers;
    # ec talks to ecd over this socket; it is the in-sandbox path builds see
    # once the host maps /nix/var/nix/ekacache into the sandbox.
    socket = "${dirOf builtins.storeDir}/var/nix/ekacache/socket";
    # ec gocacheprog keys cgo outputs on the C environment (ekacache Q-GO-9),
    # so buildGoModule may share cgo builds whose C inputs it can account for.
    keysCgoOutputs = true;
    tests = callPackage ./tests.nix { ekacache = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Compile cache for Nix builds (ec) and its per-machine daemon (ecd)";
    homepage = "https://github.com/ekala-project/ekacache";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "ec";
  };
})
