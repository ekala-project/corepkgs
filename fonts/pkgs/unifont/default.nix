{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "font-unifont";
  version = "18.0.01";

  src = fetchurl {
    url = "mirror://gnu/unifont/unifont-${finalAttrs.version}/unifont-${finalAttrs.version}.tar.gz";
    hash = "sha256-6rYIR6rDTIdodlzsx4Ifr1DeJjYYe0Urm1+lChKwC8M=";
  };

  # Install the fonts upstream ships prebuilt in font/precompiled.
  # Rebuilding them needs perl GD, bdf2psf and imagemagick, none of which
  # are packaged here.
  # TODO(corepkgs): build the fonts from the .hex sources once those exist.
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    cd font/precompiled
    v=${finalAttrs.version}
    install -Dm444 unifont-$v.pcf.gz $out/share/fonts/X11/misc/unifont.pcf.gz
    install -Dm444 unifont_csur-$v.pcf.gz $out/share/fonts/X11/misc/unifont_csur.pcf.gz
    install -Dm444 unifont-$v.bdf.gz $out/share/fonts/unifont/unifont.bdf.gz
    install -Dm444 unifont-$v.otf $out/share/fonts/opentype/unifont/unifont.otf
    install -Dm444 unifont_csur-$v.otf $out/share/fonts/opentype/unifont/unifont_csur.otf
    install -Dm444 Unifont-APL8x16-$v.psf.gz $out/share/consolefonts/Unifont-APL8x16.psf.gz

    runHook postInstall
  '';

  meta = {
    description = "Unicode font for Base Multilingual Plane";
    homepage = "https://unifoundry.com/unifont/";
    # Basically GPL2+ with font exception.
    license = with lib.licenses; [
      gpl2Plus
      fontException
    ];
    platforms = lib.platforms.all;
  };
})
