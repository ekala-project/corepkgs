{
  lib,
  stdenvNoCC,
  fetchFromGitLab,
  perl,
  xkeyboard-config,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ckbcomp";
  version = "1.242";

  src = fetchFromGitLab {
    domain = "salsa.debian.org";
    owner = "installer-team";
    repo = "console-setup";
    rev = finalAttrs.version;
    hash = "sha256-5PV1Mbg7ZGQsotwnBVz8DI77Y8ULCnoTANqBLlP3YrE=";
  };

  buildInputs = [ perl ];

  postPatch = ''
    substituteInPlace Keyboard/ckbcomp \
      --replace-fail "/usr/share/X11/xkb" "${xkeyboard-config}/share/X11/xkb"
  '';

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm0555 -t $out/bin Keyboard/ckbcomp
    install -Dm0444 -t $out/share/man/man1 man/ckbcomp.1
    runHook postInstall
  '';

  meta = {
    description = "Compiles a XKB keyboard description to a keymap suitable for loadkeys";
    homepage = "https://salsa.debian.org/installer-team/console-setup";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.unix;
    mainProgram = "ckbcomp";
  };
})
