{
  lib,
  fetchFromGitHub,
  zig,
}:

# minizign 0.1.13 declares minimum_zig_version = "0.16.0" and does not build
# with the zig 0.17 build API, so pin it to the zig release it targets.
zig.v0_16.buildZigPackage (finalAttrs: {
  pname = "minizign";
  version = "0.1.13";

  src = fetchFromGitHub {
    owner = "jedisct1";
    repo = "zig-minisign";
    tag = finalAttrs.version;
    hash = "sha256-qGOGcpmmPPMN9Tm7k31aBXnbouPWXg69KjZLFLNPldo=";
  };

  zigHash = "sha256-/ylcSBv+oPW+mcWO7ArPAR2rp1GGpmW0ajIlsQWcTJw=";

  meta = {
    description = "Minisign reimplemented in Zig";
    homepage = "https://github.com/jedisct1/zig-minisign";
    license = lib.licenses.isc;
    mainProgram = "minizign";
  };
})
