{
  lib,
  stdenv,
  buildPackages,
  fetchFromGitHub,
  fetchpatch,
  pkg-config,
  popt,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "efivar";
  version = "39";

  outputs = [
    "bin"
    "out"
    "dev"
  ];

  src = fetchFromGitHub {
    owner = "rhboot";
    repo = "efivar";
    rev = finalAttrs.version;
    hash = "sha256-s/1k5a3n33iLmSpKQT5u08xoj8ypjf2Vzln88OBrqf0=";
  };

  patches = [
    # fix build with glibc-2.44
    (fetchpatch {
      url = "https://github.com/rhboot/efivar/commit/f521cd7f584c95d8308659ab9d89d750e2bd76da.patch";
      hash = "sha256-I19UIS0tNTsEipuoMQPlTEwih1RrYPz9Q4Wy98u1z0Q=";
    })
  ];

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ popt ];
  depsBuildBuild = [ buildPackages.stdenv.cc ];

  makeFlags = [
    # The man pages need mandoc, which is not packaged.
    # TODO(corepkgs): Port mandoc and add a "man" output.
    "ENABLE_DOCS=0"
    "prefix=$(out)"
    "libdir=$(out)/lib"
    "bindir=$(bin)/bin"
    "includedir=$(dev)/include"
    "PCDIR=$(dev)/lib/pkgconfig"
  ];

  meta = {
    description = "Tools and library to manipulate EFI variables";
    homepage = "https://github.com/rhboot/efivar";
    license = lib.licenses.lgpl21Only;
    platforms = lib.platforms.linux;
    mainProgram = "efivar";
  };
})
