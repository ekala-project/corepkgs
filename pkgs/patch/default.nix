{
  lib,
  stdenv,
  fetchurl,
  ed,
  autoreconfHook,
  patch,
  runCommand,
  testers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "patch";
  version = "2.8.1";

  src = fetchurl {
    url = "mirror://gnu/patch/patch-${finalAttrs.version}.tar.xz";
    hash = "sha256-MkDHlZxTR8jtNH48QgHAM3v0JA1c8J1oiJ5Y7qujDhc=";
  };

  # This test is filesystem-dependent - observed failing on ZFS
  postPatch = lib.optionalString stdenv.hostPlatform.isFreeBSD ''
    sed -E -i -e '/bad-filenames/d' tests/Makefile.am
  '';

  nativeBuildInputs = [ autoreconfHook ];

  configureFlags = lib.optionals (stdenv.hostPlatform != stdenv.buildPlatform) [
    "ac_cv_func_strnlen_working=yes"
  ];

  nativeCheckInputs = [ ed ];

  passthru.tests = {
    version = testers.testVersion {
      package = patch;
      command = "patch --version";
    };
    simple = runCommand "patch-test" { } ''
      echo "hello" > file.txt
      echo "--- file.txt
      +++ file.txt
      @@ -1 +1 @@
      -hello
      +world" > patch.diff
      ${patch}/bin/patch file.txt patch.diff
      test "$(cat file.txt)" = "world"
      touch $out
    '';
  }
  # not cross;
  // lib.optionalAttrs (stdenv.hostPlatform.libc != "musl") {
    build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
  };

  meta = {
    description = "GNU Patch, a program to apply differences to files";
    mainProgram = "patch";
    longDescription = ''
      GNU Patch takes a patch file containing a difference listing
      produced by the diff program and applies those differences to one or
      more original files, producing patched versions.
    '';
    homepage = "https://savannah.gnu.org/projects/patch";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.all;
  };
})
