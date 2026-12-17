{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,
  docutils,
  sphinx,
  sphinxcontrib-jquery,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "sphinx-rtd-theme";
  version = "3.1.1";
  pyproject = true;

  src = fetchPypi {
    pname = "sphinx_rtd_theme";
    inherit (finalAttrs) version;
    hash = "sha256-oHWyEUFj10BQ7bAMi2k9jvKQkOwMN2aucpKDUgxOt3c=";
  };

  build-system = [ setuptools ];

  preBuild = ''
    # Don't use NPM to fetch assets. Assets are included in sdist.
    export CI=1
  '';

  dependencies = [
    docutils
    sphinx
    sphinxcontrib-jquery
  ];

  pythonRelaxDeps = [
    "docutils"
    "sphinxcontrib-jquery"
    # https://github.com/readthedocs/sphinx_rtd_theme/pull/1666
    "sphinx"
  ];

  nativeCheckInputs = [
    pytestCheckHook
  ];

  testPaths = [ "tests" ];

  disabledTests = [
    # docutils 0.21 compat
    "test_basic"
  ];

  pythonImportsCheck = [ "sphinx_rtd_theme" ];

  meta = {
    description = "Sphinx theme for readthedocs.org";
    homepage = "https://github.com/readthedocs/sphinx_rtd_theme";
    changelog = "https://github.com/readthedocs/sphinx_rtd_theme/blob/${finalAttrs.version}/docs/changelog.rst";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
