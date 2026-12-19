{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatch-fancy-pypi-readme,
  hatch-vcs,
  hatchling,
  pythonOlder,
}:

buildPythonPackage (finalAttrs: {
  pname = "platformdirs";
  version = "4.16.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "tox-dev";
    repo = "platformdirs";
    tag = finalAttrs.version;
    hash = "sha256-nie6ANAhP8uMcxp9GijNrpeqgJjUooLZHF4mY6EU3YA=";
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

  pythonImportsCheck = [ "platformdirs" ];

  meta = {
    description = "Module for determining appropriate platform-specific directories";
    homepage = "https://platformdirs.readthedocs.io/";
    changelog = "https://github.com/tox-dev/platformdirs/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
