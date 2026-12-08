{
  buildPythonPackage,
  uv-build,
  anyio,
  pytestCheckHook,
}:
buildPythonPackage {
  pname = "built-by-uv";
  version = "0.1.0";
  pyproject = true;

  # The test package ships with the uv sources; take it from the uv-build being
  # tested so that it always matches the build backend's version.
  src = "${uv-build.src}/test/packages/built-by-uv";

  build-system = [ uv-build ];

  dependencies = [ anyio ];

  pythonImportsCheck = [ "built_by_uv" ];

  nativeCheckInputs = [ pytestCheckHook ];
}
