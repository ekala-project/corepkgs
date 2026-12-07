{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  setuptools,
  pytest-cov-stub ? null,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "wcwidth";
  version = "0.9.6";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "jquast";
    repo = "wcwidth";
    tag = finalAttrs.version;
    hash = "sha256-mpyZHFONk584O7T9V+sUdb30R0xJ+eXSlu58OVbEsqQ=";
  };

  # tox.ini's pytest addopts enable coverage, but pytest-cov(-stub) is not
  # packaged here, so pytest rejects the --cov* arguments. This is a preCheck
  # (not postPatch) so it also applies to the passthru.tests derivation.
  preCheck = ''
    substituteInPlace tox.ini \
      --replace-fail "--cov-append --cov-report=html " "" \
      --replace-fail "--cov=wcwidth" ""

    # tests/conftest.py requires the compiled C extension, which only the
    # installed package has: run the tests and doctests against it instead of
    # the source tree, which would shadow it on sys.path.
    installed=$(cd / && python -c 'import os, wcwidth; print(os.path.dirname(wcwidth.__file__))')
    rm -r wcwidth
    ln -s "$installed" wcwidth
  '';

  build-system = [ setuptools ];

  nativeCheckInputs = [
    pytest-cov-stub
    pytestCheckHook
  ];

  pythonImportsCheck = [ "wcwidth" ];

  meta = {
    description = "Measures number of Terminal column cells of wide-character codes";
    longDescription = ''
      This API is mainly for Terminal Emulator implementors -- any Python
      program that attempts to determine the printable width of a string on
      a Terminal. It is implemented in python (no C library calls) and has
      no 3rd-party dependencies.
    '';
    homepage = "https://github.com/jquast/wcwidth";
    changelog = "https://github.com/jquast/wcwidth/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
