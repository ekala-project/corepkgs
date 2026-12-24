{
  lib,
  stdenv,
  fetchFromSourcehut,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "scdoc";
  version = "1.11.5";

  src = fetchFromSourcehut {
    owner = "~sircmpwn";
    repo = "scdoc";
    rev = finalAttrs.version;
    hash = "sha256-Tjafa7m+YcUTryYHnW2EF0yaXPRc3uNzWdeEucCdEso=";
  };

  outputs = [
    "out"
    "man"
    "dev"
  ];

  makeFlags = [
    "PREFIX=${placeholder "out"}"
  ];

  passthru.tests = {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "Simple man page generator written in C99 for POSIX systems";
    homepage = "https://git.sr.ht/~sircmpwn/scdoc";
    license = lib.licenses.mit;
    mainProgram = "scdoc";
    platforms = lib.platforms.unix;
  };
})
