# Generator for the system activation script.
#
# Each snippet runs in its own subshell with errexit enabled, so a failing
# snippet stops only itself. Failures are recorded and reported, the
# remaining snippets still run, and the script exits non-zero at the end.
# This matters at boot: stage-2 runs the script as PID 1, and aborting
# there would panic the kernel.
#
# The script expects the toplevel to substitute @out@ with its own path.
{
  lib,
  pkgs,
}:

let
  inherit (lib)
    attrNames
    concatMapStrings
    elem
    escapeShellArg
    filter
    concatMapStringsSep
    getBin
    ;

  # Topologically sort activation scripts by dependencies (Kahn's
  # algorithm). Dependencies on scripts that do not exist are ignored.
  sortActivationScripts =
    scripts:
    let
      sort =
        remaining: sorted:
        if remaining == [ ] then
          sorted
        else
          let
            # Scripts with no unsatisfied dependencies
            ready = filter (
              name:
              let
                deps = scripts.${name}.deps or [ ];
                unsatisfied = filter (d: elem d remaining) deps;
              in
              unsatisfied == [ ]
            ) remaining;

            newRemaining = filter (name: !(elem name ready)) remaining;
          in
          if ready == [ ] then
            throw "Circular dependency in activation scripts: ${toString remaining}"
          else
            sort newRemaining (sorted ++ ready);
    in
    sort (attrNames scripts) [ ];

  mkSnippet = name: text: ''
    # Activation script: ${name}
    (
    set -e
    ${text}
    )
    _localstatus=$?
    if [ "$_localstatus" -ne 0 ]; then
      echo "Activation script snippet ${escapeShellArg name} failed ($_localstatus)" >&2
      _status=1
      _failed+=(${escapeShellArg name})
    fi

  '';
in

{
  inherit sortActivationScripts;

  # scripts: attrset of { deps, text } as in system.activationScripts
  # path:    packages whose bin/ and sbin/ directories make up PATH
  mkActivationScript =
    {
      scripts,
      path,
      name ? "activate",
    }:
    pkgs.writeScript name ''
      #!${pkgs.runtimeShell}
      # No errexit here: every snippet below runs in its own subshell with
      # errexit, and the outer script records failures and keeps going.

      systemConfig='@out@'
      export systemConfig

      # Do not depend on the caller's PATH (sudo's secure_path, the
      # stage-2 environment, ...).
      export PATH=${concatMapStringsSep ":" (p: "${getBin p}/bin:${getBin p}/sbin") path}

      action="''${1:-switch}"
      export EKAOS_ACTION="$action"
      # For snippets ported from NixOS
      export NIXOS_ACTION="$action"

      _status=0
      _failed=()

      echo "Running activation scripts (action: $action)..."

      ${concatMapStrings (n: mkSnippet n scripts.${n}.text) (sortActivationScripts scripts)}
      # Point /run/current-system at this generation, atomically, once the
      # snippets have run.
      if ! { mkdir -p /run \
        && ln -sfn "$systemConfig" /run/.current-system.tmp \
        && mv -T /run/.current-system.tmp /run/current-system; }; then
        echo "Failed to update /run/current-system" >&2
        _status=1
      fi

      if [ "$_status" -ne 0 ]; then
        if [ "''${#_failed[@]}" -gt 0 ]; then
          echo "Activation finished with errors in: ''${_failed[*]}" >&2
        else
          echo "Activation finished with errors." >&2
        fi
        exit "$_status"
      fi

      echo "Activation complete."
    '';
}
