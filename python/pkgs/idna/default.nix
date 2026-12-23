{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  flit-core,
  hypothesis,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "idna";
  version = "3.22";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "kjd";
    repo = "idna";
    tag = "v${finalAttrs.version}";
    hash = "sha256-89kACx1pfA1cGf0ZhuvLPfwyhMwr1Dtdw0xcL1kLh8s=";
  };

  build-system = [ flit-core ];

  pythonImportsCheck = [ "idna" ];

  nativeCheckInputs = [
    hypothesis
    pytestCheckHook
  ];

  testPaths = [ "tests" ];

  meta = {
    homepage = "https://github.com/kjd/idna/";
    changelog = "https://github.com/kjd/idna/releases/tag/${finalAttrs.src.tag}";
    description = "Internationalized Domain Names in Applications (IDNA)";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.all;
  };
})
