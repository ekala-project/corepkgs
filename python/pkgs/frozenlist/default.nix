{
  lib,
  buildPythonPackage,
  cython,
  expandvars,
  fetchFromGitHub,
  pytest-cov-stub,
  pytestCheckHook,
  setuptools,
}:

buildPythonPackage (finalAttrs: {
  pname = "frozenlist";
  version = "1.8.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "aio-libs";
    repo = "frozenlist";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vkZ60qI0yQ82QSLQkBDzLnikTBQhUUuAzV+YsorrM2Q=";
  };

  build-system = [
    cython
    expandvars
    setuptools
  ];

  nativeCheckInputs = [
    pytest-cov-stub
    pytestCheckHook
  ];

  disabledTests = [
    # compares against dir(MutableSequence), which gained
    # __annotations_cache__ in Python 3.14
    "test_iface"
  ];

  testPaths = [ "tests" ];

  pythonImportsCheck = [ "frozenlist" ];

  meta = {
    description = "Python module for list-like structure";
    homepage = "https://github.com/aio-libs/frozenlist";
    changelog = "https://github.com/aio-libs/frozenlist/blob/${finalAttrs.src.tag}/CHANGES.rst";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
})
