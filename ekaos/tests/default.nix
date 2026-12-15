# ekaos test suite

{
  pkgs ? import ../.. { },
}:

{
  # A/B boot partition test
  ab-boot = pkgs.ekaosTest ./ab-boot.nix;

  # Basic boot test
  simple = pkgs.ekaosTest ./simple.nix;

  # Service management test
  service = pkgs.ekaosTest ./service.nix;

  # SQLite service test
  service-sqlite = pkgs.ekaosTest ./service-sqlite.nix;

  # HTTP server service test
  service-http = pkgs.ekaosTest ./service-http.nix;

  # Boot process test
  boot-process = pkgs.ekaosTest ./boot-process.nix;

  # Login functionality test (Phase 1)
  login = pkgs.ekaosTest ./login.nix;

  # Network and SSH test (Phase 2)
  network = pkgs.ekaosTest ./network.nix;

  # Two nodes on the shared test network
  multi-node = pkgs.ekaosTest ./multi-node.nix;

  # Port contracts (services.<name>.settings.ports -> listening port)
  port-contracts = pkgs.ekaosTest ./port-contracts.nix;

  # Critical MVP packages test (nano, cronie, timesyncd)
  critical-packages = pkgs.ekaosTest ./critical-packages.nix;

  # User services (users.services.*) module tests
  user-services = import ./user-services.nix { inherit pkgs; };

  # Home module tests (home.users namespace, eval-home, backward compat)
  home = import ./home.nix { inherit pkgs; };

  # Facter hardware auto-detection tests (pure eval, no VM)
  facter = import ./facter.nix { inherit pkgs; };

  # Activation script framework: failing snippets, PATH, current-system (no VM)
  activation-script = import ./activation-script.nix { inherit pkgs; };

  # Lightweight boot tests (no disk image, 9p nix store)
  boot-to-multiuser = import ./boot-to-multiuser.nix { inherit pkgs; };

  # Declarative unit enablement and unit directory reconciliation
  unit-enablement = import ./unit-enablement.nix { inherit pkgs; };
}
