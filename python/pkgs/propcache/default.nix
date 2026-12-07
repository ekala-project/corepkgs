{
  lib,
  buildPythonPackage,
  cython,
  expandvars,
  fetchFromGitHub,
  pytest-cov-stub,
  pytest-xdist,
  pytestCheckHook,
  setuptools,
}:

buildPythonPackage (finalAttrs: {
  pname = "propcache";
  version = "0.5.4";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "aio-libs";
    repo = "propcache";
    tag = "v${finalAttrs.version}";
    hash = "sha256-grCraF0j7ytCungRVke841eiGp5ixbQlbtQocdZg/60=";
  };

  build-system = [
    cython
    expandvars
    setuptools
  ];

  nativeCheckInputs = [
    # tests/test_pep517_backend.py imports the build backend
    expandvars
    setuptools
    pytest-cov-stub
    pytest-xdist
    pytestCheckHook
  ];

  testPaths = [
    "tests"
    "pytest.ini"
    # tests/test_pep517_backend.py imports the in-tree build backend
    "packaging"
  ];

  pythonImportsCheck = [ "propcache" ];

  meta = {
    description = "Fast property caching";
    homepage = "https://github.com/aio-libs/propcache";
    changelog = "https://github.com/aio-libs/propcache/blob/${finalAttrs.src.tag}/CHANGES.rst";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
})
