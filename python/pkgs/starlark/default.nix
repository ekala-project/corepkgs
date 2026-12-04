{
  lib,
  buildPythonPackage,
  fetchPypi,

  # build-system
  hatchling,
}:

buildPythonPackage (finalAttrs: {
  pname = "starlark";
  # remarshal pins starlark < 0.6
  version = "0.5.0";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-Mh4dB9/8jInrN5RVc6WejkqWWm+Iy4cUEBD99SR465E=";
  };

  build-system = [ hatchling ];

  pythonImportsCheck = [ "starlark" ];

  meta = {
    description = "Starlark in pure Python";
    homepage = "https://github.com/dbohdan/starlark-python";
    changelog = "https://github.com/dbohdan/starlark-python/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
  };
})
