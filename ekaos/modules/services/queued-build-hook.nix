# queued-build-hook — async post-build hook for Nix
#
# Nix's post-build-hook only enqueues the built paths on a unix socket and
# returns immediately; a socket-activated daemon runs the actual hook
# (e.g. uploading to a binary cache) with retries and bounded concurrency,
# so builds never wait on it.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.services.queued-build-hook;

  socketPath = "${cfg.socketDirectory}/async-nix-post-build-hook.sock";

  enqueueScript = pkgs.writeShellScript "queued-build-hook-enqueue" cfg.enqueueScriptContent;

  hook =
    if cfg.postBuildScript != null then
      cfg.postBuildScript
    else
      pkgs.writeShellScript "queued-build-hook-hook" cfg.postBuildScriptContent;

  # Load UPPER_SNAKE credentials as environment variables, then hand over to
  # the daemon. Other credentials stay readable via $CREDENTIALS_DIRECTORY.
  daemonScript = pkgs.writeShellScript "queued-build-hook-daemon" ''
    set -euo pipefail
    shopt -u nullglob
    if [[ -n "''${CREDENTIALS_DIRECTORY:-}" ]]; then
      for file in "$CREDENTIALS_DIRECTORY"/*; do
        key=$(basename "$file")
        if [[ $key =~ ^[A-Z0-9_]+$ ]]; then
          echo "Environ $key"
          export "$key=$(< "$file")"
        fi
      done
    fi
    exec ${getExe cfg.package} daemon \
      --hook ${hook} \
      --retry-interval ${toString cfg.retryInterval} \
      --retries ${toString cfg.retries} \
      --concurrency ${toString cfg.concurrency}
  '';

in

{
  options = {
    services.queued-build-hook = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether to enable queued-build-hook.

          When enabled, Nix's post-build-hook enqueues build outputs on a
          unix socket, and a separate daemon runs
          {option}`postBuildScriptContent` on them asynchronously, with
          retries (e.g. to upload them to a binary cache).
        '';
      };

      package = mkOption {
        type = types.package;
        default = pkgs.queued-build-hook;
        defaultText = literalExpression "pkgs.queued-build-hook";
        description = "The queued-build-hook package to use.";
      };

      description = mkOption {
        type = types.str;
        default = "Run nix post build hooks asynchronously";
        description = "Service description.";
      };

      command = mkOption {
        type = types.str;
        internal = true;
        description = "Command to run (set automatically).";
      };

      args = mkOption {
        type = types.listOf types.str;
        internal = true;
        default = [ ];
        description = "Command arguments (set automatically).";
      };

      user = mkOption {
        type = types.str;
        default = "queued-build-hook";
        description = ''
          User to run the daemon as. It is a systemd DynamicUser, so it
          needs no entry in users.users.
        '';
      };

      restartPolicy = mkOption {
        type = types.str;
        default = "on-failure";
        description = "Restart policy.";
      };

      environment = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Environment variables for the daemon.";
      };

      systemd = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        description = "Systemd-specific options.";
      };

      socketDirectory = mkOption {
        type = types.path;
        default = "/var/lib/nix";
        description = "Directory holding the daemon's unix socket.";
      };

      socketUser = mkOption {
        type = types.str;
        default = "root";
        description = "User with read/write access to the unix socket.";
      };

      socketGroup = mkOption {
        type = types.str;
        default = "nixbld";
        description = "Group with read/write access to the unix socket.";
      };

      retryInterval = mkOption {
        type = types.ints.unsigned;
        default = 1;
        description = ''
          Seconds between attempts to run the hook for a path after a
          failure.
        '';
      };

      retries = mkOption {
        type = types.ints.unsigned;
        default = 5;
        description = ''
          Maximum attempts to run the hook for a path before dropping it.
        '';
      };

      concurrency = mkOption {
        type = types.ints.unsigned;
        default = 0;
        description = ''
          Maximum number of hooks run at the same time; 0 means no limit.
        '';
      };

      enqueueScriptContent = mkOption {
        type = types.lines;
        default = ''
          exec ${getExe cfg.package} queue --socket "${socketPath}"
        '';
        defaultText = literalExpression ''
          '''
            exec ''${getExe cfg.package} queue --socket "''${cfg.socketDirectory}/async-nix-post-build-hook.sock"
          '''
        '';
        description = ''
          The script Nix runs as its post-build-hook. It passes the built
          paths to the daemon. Customise it to e.g. skip some paths, or
          handle some synchronously with `queued-build-hook wait`.
        '';
      };

      postBuildScript = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = ''
          Script the daemon runs for each queued build. Takes precedence
          over {option}`postBuildScriptContent`.
        '';
      };

      postBuildScriptContent = mkOption {
        type = types.nullOr types.lines;
        default = null;
        example = ''
          set -euf
          export IFS=' '
          exec nix copy --to "s3://my-cache" $OUT_PATHS
        '';
        description = ''
          Content of the script the daemon runs for each queued build.

          Available environment variables:
          - OUT_PATHS: space-separated list of output paths
          - DRV_PATH: the derivation that was built
        '';
      };

      credentials = mkOption {
        type = types.attrsOf types.str;
        default = { };
        example = {
          AWS_SHARED_CREDENTIALS_FILE = "/run/keys/aws-credentials";
          binary-cache-key = "/run/keys/binary-cache-key";
        };
        description = ''
          Credential files loaded into the daemon (systemd LoadCredential).
          Values are absolute paths. UPPER_SNAKE keys are also exported as
          environment variables holding the file's contents; all keys are
          readable as files under $CREDENTIALS_DIRECTORY.
        '';
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.postBuildScript != null || cfg.postBuildScriptContent != null;
        message = "services.queued-build-hook: set postBuildScript or postBuildScriptContent.";
      }
    ];

    nix.settings.post-build-hook = "${enqueueScript}";

    services.queued-build-hook = {
      command = "${daemonScript}";
      args = [ ];
      environment.HOME = "/var/lib/async-nix-post-build-hook";

      systemd = {
        socket = {
          description = "Async nix post build hooks socket";
          listenStreams = [ socketPath ];
          socketConfig = {
            SocketMode = "0660";
            SocketUser = cfg.socketUser;
            SocketGroup = cfg.socketGroup;
          };
        };

        serviceConfig = {
          DynamicUser = true;
          Group = cfg.user;
          LoadCredential = mapAttrsToList (key: path: "${key}:${path}") cfg.credentials;
          # Running hooks are children of the daemon; let them finish.
          KillMode = "process";
          # Keep the socket fd across daemon restarts.
          FileDescriptorStoreMax = 1;
          StateDirectory = "async-nix-post-build-hook";
        };
      };
    };
  };
}
