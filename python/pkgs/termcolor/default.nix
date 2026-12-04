{
  lib,
  buildPythonPackage,
  fetchPypi,

  # build-system
  hatch-vcs,
  hatchling,
}:

buildPythonPackage (finalAttrs: {
  pname = "termcolor";
  version = "3.3.0";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-NIhxymSOxqmpg6E6tibArM4C9RW54ZgzMrF695eVIcU=";
  };

  postPatch = ''
    # Unknown classifier to older trove-classifiers
    sed -i "/Programming Language :: Python :: 3.15/d" pyproject.toml
  '';

  build-system = [
    hatch-vcs
    hatchling
  ];

  pythonImportsCheck = [ "termcolor" ];

  meta = {
    description = "ANSI color formatting for output in terminal";
    homepage = "https://github.com/termcolor/termcolor";
    changelog = "https://github.com/termcolor/termcolor/releases/tag/${finalAttrs.version}";
    license = lib.licenses.mit;
  };
})
