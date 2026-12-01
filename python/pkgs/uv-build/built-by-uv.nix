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

  # use uv-build's own source, so the test matches the backend being tested
  src = "${uv-build.src}/test/packages/built-by-uv";

  build-system = [ uv-build ];

  dependencies = [ anyio ];

  pythonImportsCheck = [ "built_by_uv" ];

  nativeCheckInputs = [ pytestCheckHook ];
}
