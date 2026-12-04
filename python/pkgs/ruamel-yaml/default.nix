{
  lib,
  buildPythonPackage,
  fetchPypi,

  # build-system
  setuptools,
}:

buildPythonPackage (finalAttrs: {
  pname = "ruamel-yaml";
  version = "0.19.1";
  pyproject = true;

  src = fetchPypi {
    pname = "ruamel_yaml";
    inherit (finalAttrs) version;
    hash = "sha256-U+tmzSeEnv+Wjr+PC/YfRs2sLaHR81dt1MzumyXDGZM=";
  };

  build-system = [ setuptools ];

  # The libyaml-based C loader (ruamel.yaml.clib) is optional since 0.19;
  # the pure-Python implementation is used without it.

  pythonImportsCheck = [ "ruamel.yaml" ];

  meta = {
    description = "YAML parser/emitter that supports roundtrip preservation of comments, seq/map flow style, and map key order";
    homepage = "https://sourceforge.net/projects/ruamel-yaml/";
    license = lib.licenses.mit;
  };
})
