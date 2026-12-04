{
  lib,
  buildPythonPackage,
  fetchFromGitHub,

  # build-system
  poetry-core,

  # dependencies
  cbor2,
  colorama,
  ruamel-yaml,
  starlark,
  termcolor,
  tomli,
  tomlkit,
  u-msgpack-python,

  # tests
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "remarshal";
  version = "2.1.4";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "remarshal-project";
    repo = "remarshal";
    tag = "v${finalAttrs.version}";
    hash = "sha256-QMz8XNdoI0ZNox7ah7flr67K7573y3rjWdHgOba1Rhg=";
  };

  build-system = [ poetry-core ];

  dependencies = [
    cbor2
    colorama
    ruamel-yaml
    starlark
    termcolor
    tomli
    tomlkit
    u-msgpack-python
  ];

  pythonRelaxDeps = [
    # downstream package sets may provide cbor2 6.x
    "cbor2"
    # tomli >= 2.4 is only required for TOML 1.1 input; bumping tomli here
    # would rebuild most of the Python build tooling
    "tomli"
  ];

  nativeCheckInputs = [ pytestCheckHook ];

  testPaths = [
    "example.cbor"
    "example.json"
    "example.msgpack"
    "example.py"
    "example.toml"
    "example.yaml"
    "tests"
  ];

  disabledTests = [
    # TOML 1.1 input requires tomli >= 2.4
    "test_toml_1_1_e_escape"
    "test_toml_1_1_hex_escape"
    "test_toml_1_1_inline_table"
    "test_toml_1_1_optional_seconds"
  ];

  pythonImportsCheck = [ "remarshal" ];

  meta = {
    description = "Convert between CBOR, JSON, MessagePack, TOML, and YAML";
    homepage = "https://github.com/remarshal-project/remarshal";
    changelog = "https://github.com/remarshal-project/remarshal/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    mainProgram = "remarshal";
  };
})
