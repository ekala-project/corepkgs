# Activation script framework tests (no VM)
#
# Builds a synthetic activation script with the same generator as
# system.build.activationScript and runs it in the build sandbox. The
# snippets only write below $out, and /run is redirected there too.
{ pkgs }:

let
  inherit (pkgs) lib;

  activationLib = import ../lib/activation-script.nix { inherit lib pkgs; };

  script = activationLib.mkActivationScript {
    path = [ pkgs.coreutils ];
    scripts = {
      first = {
        deps = [ ];
        text = ''
          echo first >> "$TEST_ROOT/order"
          echo "$EKAOS_ACTION" > "$TEST_ROOT/action"
        '';
      };
      broken = {
        deps = [ "first" ];
        text = ''
          echo broken >> "$TEST_ROOT/order"
          false
          echo after-false >> "$TEST_ROOT/order"
        '';
      };
      exits = {
        deps = [ "broken" ];
        text = ''
          echo exits >> "$TEST_ROOT/order"
          exit 0
        '';
      };
      last = {
        deps = [
          "broken"
          "exits"
        ];
        text = ''
          echo last >> "$TEST_ROOT/order"
          # Snippets see the new generation through $systemConfig
          echo "$systemConfig" > "$TEST_ROOT/systemConfig"
          # The script sets its own PATH
          echo "$PATH" > "$TEST_ROOT/path"
        '';
      };
    };
  };
in
pkgs.runCommand "ekaos-activation-script-test" { } ''
  mkdir -p $out/root $out/system
  export TEST_ROOT=$out/root

  # Keep everything inside $out: substitute the generation path and move
  # /run below the test root.
  sed -e "s|@out@|$out/system|g" -e "s| /run| $TEST_ROOT/run|g" ${script} > activate
  chmod +x activate
  grep -q "$TEST_ROOT/run/current-system" activate

  rc=0
  PATH=/nonexistent ./activate test > log 2>&1 || rc=$?
  cat log

  fail() {
    echo "FAIL: $*" >&2
    exit 1
  }

  [ "$rc" -ne 0 ] || fail "script exited 0 despite a failing snippet"
  printf '%s\n' first broken exits last | cmp - "$TEST_ROOT/order" \
    || fail "unexpected snippet order: $(cat "$TEST_ROOT/order")"
  grep -q "snippet broken failed" log || fail "failure of 'broken' not reported"
  grep -q "errors in: broken" log || fail "failed snippets not summarised"
  ! grep -q "snippet exits failed" log || fail "'exit 0' counted as failure"
  [ "$(cat "$TEST_ROOT/action")" = test ] || fail "EKAOS_ACTION not exported"
  [ "$(cat "$TEST_ROOT/systemConfig")" = "$out/system" ] || fail "systemConfig not exported"
  [ "$(cat "$TEST_ROOT/path")" = "${pkgs.coreutils}/bin:${pkgs.coreutils}/sbin" ] \
    || fail "PATH not set by the script"
  [ "$(readlink "$TEST_ROOT/run/current-system")" = "$out/system" ] \
    || fail "current-system not updated"
  [ ! -e "$TEST_ROOT/run/.current-system.tmp" ] || fail "temporary link left behind"

  echo "PASS"
''
