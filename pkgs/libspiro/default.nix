{
  lib,
  stdenv,
  pkg-config,
  autoreconfHook,
  fetchFromGitHub,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libspiro";
  version = "20261231";

  src = fetchFromGitHub {
    owner = "fontforge";
    repo = "libspiro";
    tag = finalAttrs.version;
    hash = "sha256-wLrjRYUnM9Z3rjACpgOq+pIiUpLIB9j4+zhVGc4LVnw=";
  };

  nativeBuildInputs = [
    pkg-config
    autoreconfHook
  ];

  meta = {
    description = "Library that simplifies the drawing of beautiful curves";
    homepage = "https://github.com/fontforge/libspiro";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.unix;
  };
})
