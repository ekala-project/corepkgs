{
  lib,
  buildPythonPackage,
  hatchling,
}:

buildPythonPackage {
  pname = "pytest-cov-stub";
  # please use pythonRemoveDeps rather than change this version
  version = (lib.importTOML ./src/pyproject.toml).project.version;
  pyproject = true;

  src = ./src;

  build-system = [ hatchling ];

  meta = {
    description = "Checkphase stub for pytest-cov";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
