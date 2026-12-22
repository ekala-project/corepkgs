{
  lib,
  buildPythonPackage,
  pythonOlder,
  fetchPypi,
  setuptools,
  pybind11,
  re2,
}:

buildPythonPackage (finalAttrs: {
  pname = "google-re2";
  version = "1.1.20261208";
  pyproject = true;

  disabled = pythonOlder "3.8";

  src = fetchPypi {
    pname = "google_re2";
    inherit (finalAttrs) version;
    hash = "sha256-VpjR/Xk20TJn0WI024dIVsi47oV2S5U3z8fUwJ74KVE=";
  };

  build-system = [ setuptools ];

  buildInputs = [ re2 ];

  dependencies = [ pybind11 ];

  pythonImportsCheck = [ "re2" ];

  meta = {
    description = "RE2 Python bindings";
    homepage = "https://github.com/google/re2";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.unix;
  };
})
