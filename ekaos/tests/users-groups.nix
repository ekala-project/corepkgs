# Account state across generations (no VM)
#
# Runs the users activation step (update-users-groups) of a sequence of
# evaluated generations against a scratch root, with imperative changes
# in between, and checks that:
#   - automatically allocated uids/gids never change when accounts are
#     added or removed, and a removed account's id is not reused
#   - hashedPassword is always applied, a password changed with passwd(1)
#     otherwise survives, and initialPassword only applies on creation
#   - imperative accounts and group members are kept with mutableUsers
#     and dropped without it
#   - the first run after the static /etc/passwd keeps its ids
#
# Usage:
#   nix-build ekaos/tests/users-groups.nix
{
  pkgs ? import ../../. { },
}:

let
  inherit (pkgs) lib;

  evalEkaos =
    modules:
    (import ../eval-config.nix { inherit lib pkgs; }) {
      modules = [
        {
          serviceManager.systemd.enable = lib.mkDefault true;
          fileSystems."/" = {
            device = "/dev/null";
            fsType = "ext4";
          };
        }
      ]
      ++ modules;
    };

  aliceHash = "$6$declared$alice";

  generation =
    {
      users,
      mutable ? true,
    }:
    let
      build =
        (evalEkaos [
          {
            users.mutableUsers = mutable;
            users.users =
              lib.genAttrs users (name: {
                isNormalUser = true;
              })
              // {
                alice = {
                  isNormalUser = true;
                  extraGroups = [ "wheel" ];
                  hashedPassword = aliceHash;
                };
                bob = {
                  isNormalUser = true;
                  initialPassword = "changeme";
                };
              };
            users.groups.devs.members = [ "alice" ];
          }
        ]).config.system.build;
    in
    pkgs.writeShellScript "activate-users" ''
      ${build.updateUsersGroups} ${build.usersGroupsSpec}
    '';

  gen1 = generation { users = [ "aaron" ]; };
  gen2 = generation { users = [ "dave" ]; };
  gen3 = generation {
    users = [
      "aaron"
      "dave"
    ];
  };
  gen4 = generation {
    users = [
      "aaron"
      "dave"
    ];
    mutable = false;
  };
  gen5 = generation {
    users = [
      "aaron"
      "dave"
      "erin"
    ];
  };
in
pkgs.runCommand "ekaos-users-groups-test"
  {
    nativeBuildInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gawk
    ];
  }
  ''
    export EKAOS_USERS_ROOT=$PWD/root
    root=$EKAOS_USERS_ROOT
    failures=0
    aliceHash='${aliceHash}'

    check() {
      if eval "$2"; then
        echo "ok: $1"
      else
        echo "FAIL: $1"
        failures=$((failures + 1))
      fi
    }
    field() { awk -F: -v n="$2" -v f="$3" '$1 == n { print $f }' "$root/etc/$1"; }
    uid() { field passwd "$1" 3; }
    hash() { field shadow "$1" 2; }
    members() { field group "$1" 4; }

    # Generation 0: the static files of a generation from before
    # update-users-groups (8-field shadow lines, no state directory)
    mkdir -p $root/etc
    cat > $root/etc/passwd <<'EOF'
    root:x:0:0:System administrator:/root:/run/current-system/sw/bin/bash
    alice:x:1000:100::/home/alice:/run/current-system/sw/bin/bash
    bob:x:1001:100::/home/bob:/run/current-system/sw/bin/bash
    nobody:x:65534:65534:Unprivileged account:/var/empty:/run/current-system/sw/bin/nologin
    EOF
    cat > $root/etc/group <<'EOF'
    root:x:0:
    wheel:x:1:alice
    users:x:100:
    devs:x:1000:alice
    nogroup:x:65534:
    EOF
    cat > $root/etc/shadow <<'EOF'
    root:!:1:::::
    alice:$6$declared$alice:1:::::
    bob:$6$legacy$bob:1:::::
    nobody:!:1:::::
    EOF

    echo "== gen1: upgrade, add aaron (sorts before alice and bob)"
    ${gen1}
    check "alice keeps 1000" '[ "$(uid alice)" = 1000 ]'
    check "bob keeps 1001" '[ "$(uid bob)" = 1001 ]'
    check "aaron gets a new id" '[ "$(uid aaron)" = 1002 ]'
    check "devs keeps 1000" '[ "$(field group devs 3)" = 1000 ]'
    check "bob's existing hash kept (no initialPassword reset)" '[ "$(hash bob)" = "\$6\$legacy\$bob" ]'
    check "aaron locked" '[ "$(hash aaron)" = "!" ]'
    check "shadow lines have 9 fields" '[ "$(awk -F: "NF != 9" $root/etc/shadow)" = "" ]'
    check "shadow is 0600" '[ "$(stat -c %a $root/etc/shadow)" = 600 ]'
    check "passwd is 0644" '[ "$(stat -c %a $root/etc/passwd)" = 644 ]'
    check "aaron's home created 0700" '[ "$(stat -c %a $root/home/aaron)" = 700 ]'
    check "uid-map recorded" 'grep -q "\"aaron\": 1002" $root/var/lib/ekaos/uid-map'

    echo "== imperative changes"
    # passwd bob; passwd alice; useradd carol; gpasswd -a carol wheel/devs
    sed -i 's|^bob:[^:]*:|bob:$6$changed$bob:|; s|^alice:[^:]*:|alice:$6$changed$alice:|' $root/etc/shadow
    echo 'carol:x:1003:100::/home/carol:/bin/sh' >> $root/etc/passwd
    echo 'carol:$6$carol:20000:0:99999:7:::' >> $root/etc/shadow
    sed -i 's/^wheel:x:1:alice$/wheel:x:1:alice,carol/; s/^devs:x:1000:alice$/devs:x:1000:alice,carol/' $root/etc/group
    echo 'carols:x:1001:carol' >> $root/etc/group

    echo "== gen2: remove aaron, add dave"
    ${gen2}
    check "aaron removed" '! grep -q "^aaron:" $root/etc/passwd $root/etc/shadow'
    check "alice still 1000" '[ "$(uid alice)" = 1000 ]'
    check "bob still 1001" '[ "$(uid bob)" = 1001 ]'
    check "dave does not reuse aaron's or carol's id" '[ "$(uid dave)" = 1004 ]'
    check "bob's passwd(1) change kept" '[ "$(hash bob)" = "\$6\$changed\$bob" ]'
    check "alice's hashedPassword re-applied" '[ "$(hash alice)" = "$aliceHash" ]'
    check "carol kept" '[ "$(uid carol)" = 1003 ] && [ "$(hash carol)" = "\$6\$carol" ]'
    check "carol's shadow line kept verbatim" 'grep -qx "carol:\$6\$carol:20000:0:99999:7:::" $root/etc/shadow'
    check "carols group kept" '[ "$(field group carols 3)" = 1001 ]'
    check "carol still in wheel" '[ "$(members wheel)" = alice,carol ]'
    check "carol still in devs" '[ "$(members devs)" = alice,carol ]'

    echo "== gen3: re-add aaron"
    ${gen3}
    check "aaron gets 1002 back" '[ "$(uid aaron)" = 1002 ]'
    check "dave still 1004" '[ "$(uid dave)" = 1004 ]'
    check "alice still 1000" '[ "$(uid alice)" = 1000 ]'

    echo "== gen4: mutableUsers = false"
    ${gen4}
    check "carol dropped" '! grep -q "^carol:" $root/etc/passwd $root/etc/shadow'
    check "carols group dropped" '! grep -q "^carols:" $root/etc/group'
    check "wheel only declared members" '[ "$(members wheel)" = alice ]'
    check "bob's password still kept" '[ "$(hash bob)" = "\$6\$changed\$bob" ]'
    check "ids unchanged" '[ "$(uid alice):$(uid bob):$(uid aaron):$(uid dave)" = 1000:1001:1002:1004 ]'

    echo "== gen5: mutableUsers = true, add erin"
    ${gen5}
    check "erin does not reuse carol's id" '[ "$(uid erin)" = 1005 ]'
    check "ids unchanged" '[ "$(uid alice):$(uid bob):$(uid aaron):$(uid dave)" = 1000:1001:1002:1004 ]'

    echo "== fresh install"
    export EKAOS_USERS_ROOT=$PWD/fresh
    root=$EKAOS_USERS_ROOT
    ${gen5}
    check "root present" '[ "$(uid root)" = 0 ]'
    check "nobody present" '[ "$(uid nobody)" = 65534 ]'
    check "ids by name on a fresh machine" '[ "$(uid aaron):$(uid alice):$(uid bob)" = 1000:1001:1002 ]'
    check "bob gets initialPassword hashed" 'case "$(hash bob)" in "\$6\$"*) true ;; *) false ;; esac'
    bobHash=$(hash bob)
    ${gen5}
    check "initialPassword not re-hashed" '[ "$(hash bob)" = "$bobHash" ]'

    if [ "$failures" -ne 0 ]; then
      echo "$failures check(s) failed"
      exit 1
    fi
    mkdir -p $out
    cp -r $PWD/root/etc $PWD/root/var/lib/ekaos $out/
  ''
