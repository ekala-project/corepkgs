{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  poetry-core,
  pkg-config,
  pytestCheckHook,
  setuptools,
}:

buildPythonPackage (finalAttrs: {
  pname = "pkgconfig";
  version = "1.5.5";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "matze";
    repo = "pkgconfig";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uuLUGRNLCR3NS9g6OPCI+qG7tPWsLhI3OE5WmSI3vm8=";
  };

  postPatch = ''
    # distutils was removed in Python 3.12
    # https://github.com/matze/pkgconfig/issues/64
    substituteInPlace test_pkgconfig.py \
      --replace-fail "from distutils.core import Extension" "from setuptools import Extension"

    substituteInPlace pkgconfig/pkgconfig.py \
      --replace-fail "pkg_config_exe = os.environ.get('PKG_CONFIG', None) or 'pkg-config'" "pkg_config_exe = '${pkg-config}/bin/${pkg-config.targetPrefix}pkg-config'"

    # those pc files are missing and pkg-config validates that they exist
    substituteInPlace data/fake-openssl.pc \
      --replace-fail "Requires: libssl libcrypto" ""
  '';

  build-system = [ poetry-core ];

  nativeCheckInputs = [
    pytestCheckHook
    setuptools
  ];

  testPaths = [
    "test_pkgconfig.py"
    "data"
  ];

  pythonImportsCheck = [ "pkgconfig" ];

  meta = {
    description = "Interface Python with pkg-config";
    homepage = "https://github.com/matze/pkgconfig";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
