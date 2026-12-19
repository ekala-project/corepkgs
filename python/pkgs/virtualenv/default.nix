{
  lib,
  buildPythonPackage,
  pythonOlder,
  isPyPy,
  distlib,
  fetchPypi,
  filelock,
  hatch-fancy-pypi-readme,
  hatch-vcs,
  hatchling,
  packaging,
  platformdirs,
  python-discovery,
}:

buildPythonPackage (finalAttrs: {
  pname = "virtualenv";
  version = "21.19.0";
  pyproject = true;

  disabled = pythonOlder "3.9";

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-EjsZjha9RwCwLAFRPRw8Tpf7DvsZzbdsQ0uxo1henQU=";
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

  dependencies = [
    distlib
    filelock
    packaging
    platformdirs
    python-discovery
  ];

  # Requires packaging>=26.3; the APIs it uses (specifiers, versions,
  # canonicalize_name, parse_wheel_filename) are available in older releases.
  pythonRelaxDeps = [ "packaging" ];

  # nativeCheckInputs = [
  #   cython
  #   flaky
  #   pytest-freezegun
  #   pytest-mock
  #   pytest-timeout
  #   pytestCheckHook
  # ]
  # ++ lib.optionals (!isPyPy) [ time-machine ];

  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  disabledTestPaths = [
    # Ignore tests which require network access
    "tests/unit/create/test_creator.py"
    "tests/unit/seed/embed/test_bootstrap_link_via_app_data.py"
  ];

  disabledTests = [
    # Network access
    "test_create_no_seed"
    "test_seed_link_via_app_data"
    # Permission Error
    "test_bad_exe_py_info_no_raise"
    # https://github.com/pypa/virtualenv/issues/2933
    # https://github.com/pypa/virtualenv/issues/2939
    "test_py_info_cache_invalidation_on_py_info_change"
  ]
  ++ lib.optionals (pythonOlder "3.11") [ "test_help" ]
  ++ lib.optionals isPyPy [
    # encoding problems
    "test_bash"
    # permission error
    "test_can_build_c_extensions"
    # fails to detect pypy version
    "test_discover_ok"
  ];

  pythonImportsCheck = [ "virtualenv" ];

  meta = {
    description = "Tool to create isolated Python environments";
    mainProgram = "virtualenv";
    homepage = "http://www.virtualenv.org";
    changelog = "https://github.com/pypa/virtualenv/blob/${finalAttrs.version}/docs/changelog.rst";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
