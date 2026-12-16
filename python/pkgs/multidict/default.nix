{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  pythonOlder,
  setuptools,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "multidict";
  version = "7.3.0";
  pyproject = true;

  disabled = pythonOlder "3.11";

  src = fetchFromGitHub {
    owner = "aio-libs";
    repo = "multidict";
    tag = "v${finalAttrs.version}";
    hash = "sha256-jGVLdgyBs7oq/B0ahIp5pnnvNyNuc1OzgbhGar76xS8=";
  };

  build-system = [ setuptools ];

  nativeCheckInputs = [ pytestCheckHook ];

  testPaths = [ "tests" ];

  pythonImportsCheck = [ "multidict" ];

  meta = {
    description = "Multidict implementation";
    homepage = "https://github.com/aio-libs/multidict";
    changelog = "https://github.com/aio-libs/multidict/blob/v${finalAttrs.version}/CHANGES.rst";
    license = lib.licenses.asl20;
    platforms = lib.platforms.unix;
  };
})
