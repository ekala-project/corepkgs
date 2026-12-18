{
  lib,
  buildPythonPackage,
  fetchPypi,
  hatch-fancy-pypi-readme,
  hatch-vcs,
  hatchling,
  pytest-asyncio,
  pytest-mock,
  pytest-timeout,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "filelock";
  version = "4.6.2";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-Cx8oU7qOJJcxalyN8Z8CwtZY08Q3SiQgalyKCwcfh0o=";
  };

  # Upstream wraps hatchling in python-sbom-backend to embed a PEP 770 SBOM
  # in the wheel; build with hatchling directly instead.
  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail 'build-backend = "python_sbom_backend:hatchling"' 'build-backend = "hatchling.build"' \
      --replace-fail '"python-sbom-backend>=0.1",' ""
  '';

  build-system = [
    hatch-fancy-pypi-readme
    hatch-vcs
    hatchling
  ];

  nativeCheckInputs = [
    pytest-asyncio
    pytest-mock
    pytest-timeout
    pytestCheckHook
  ];

  testPaths = [
    "tests"
    "tasks" # capabilities module needed by conftest.py
  ];

  pythonImportsCheck = [ "filelock" ];

  disabledTestPaths = [
    # Circular dependency with virtualenv
    "tests/test_installed_package.py"
  ];

  disabledTests = [
    # Reads docs/how-to.rst, which is not part of the test sources
    "test_documented_cache_lock_name"
  ];

  meta = {
    changelog = "https://github.com/tox-dev/py-filelock/releases/tag/${finalAttrs.version}";
    description = "Platform independent file lock for Python";
    homepage = "https://github.com/benediktschmitt/py-filelock";
    license = lib.licenses.unlicense;
    platforms = lib.platforms.all;
  };
})
