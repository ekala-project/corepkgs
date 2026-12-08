{
  lib,
  buildPythonPackage,
  fetchPypi,

  # build-system
  hatchling,
}:

buildPythonPackage (finalAttrs: {
  pname = "colorama";
  version = "0.4.6";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-CGlfXLftbgUxogVyaXKXJzxHuMrlpj/8bW7VwgG+bkQ=";
  };

  build-system = [ hatchling ];

  pythonImportsCheck = [ "colorama" ];

  meta = {
    description = "Cross-platform colored terminal text";
    homepage = "https://github.com/tartley/colorama";
    license = lib.licenses.bsd3;
  };
})
