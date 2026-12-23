{
  lib,
  buildPythonPackage,
  pythonOlder,
  fetchFromGitHub,
  cython,
  setuptools,
  libyaml,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "pyyaml";
  version = "6.0.5";
  pyproject = true;

  disabled = pythonOlder "3.8";

  src = fetchFromGitHub {
    owner = "yaml";
    repo = "pyyaml";
    tag = finalAttrs.version;
    hash = "sha256-HOc6K4EXLW+v8pStka4y8s5XcLX1YdzRzgYbfg4Z92M=";
  };

  build-system = [
    cython
    setuptools
  ];

  buildInputs = [ libyaml ];

  pythonImportsCheck = [ "yaml" ];

  nativeCheckInputs = [ pytestCheckHook ];

  testPaths = [ "tests" ];

  meta = {
    changelog = "https://github.com/yaml/pyyaml/blob/${finalAttrs.src.rev}/CHANGES";
    description = "Next generation YAML parser and emitter for Python";
    homepage = "https://github.com/yaml/pyyaml";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
})
