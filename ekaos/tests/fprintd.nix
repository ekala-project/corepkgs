# services.fprintd: unit installation and D-Bus activation.
#
# fprintd itself lives in ekapkgs, so the test substitutes a stand-in package
# with the same layout as fprintd: a Type=dbus fprintd.service in
# lib/systemd/system, a net.reactivated.Fprint D-Bus service file that
# delegates to it with SystemdService=, and the bus policy that lets root own
# the name. The daemon is dbus-test-tool, which claims the name and echoes
# method calls.
#
# From a unit that runs once boot has finished, the checker verifies that the
# unit is installed, that calling net.reactivated.Fprint activates it through
# the bus, and that `systemctl start fprintd` works after a stop.

{ pkgs }:

let
  inherit (pkgs) lib;

  mkBootTest = import ../lib/testing/boot-test.nix {
    inherit lib pkgs;
  };

  dbusTestTool = lib.getExe' pkgs.dbus "dbus-test-tool";

  fakeFprintd = pkgs.runCommand "fake-fprintd" { } ''
    test -x ${dbusTestTool}
    mkdir -p $out/lib/systemd/system $out/share/dbus-1/system-services $out/share/dbus-1/system.d

    cat > $out/lib/systemd/system/fprintd.service <<EOF
    [Unit]
    Description=Fingerprint Authentication Daemon (test stand-in)

    [Service]
    Type=dbus
    BusName=net.reactivated.Fprint
    ExecStart=${dbusTestTool} echo --system --name=net.reactivated.Fprint
    StateDirectory=fprint
    StateDirectoryMode=0700
    EOF

    cat > $out/share/dbus-1/system-services/net.reactivated.Fprint.service <<EOF
    [D-BUS Service]
    Name=net.reactivated.Fprint
    Exec=${dbusTestTool} echo --system --name=net.reactivated.Fprint
    User=root
    SystemdService=fprintd.service
    EOF

    cat > $out/share/dbus-1/system.d/net.reactivated.Fprint.conf <<EOF
    <!DOCTYPE busconfig PUBLIC
     "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN"
     "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
    <busconfig>
      <policy user="root">
        <allow own="net.reactivated.Fprint"/>
      </policy>
      <policy context="default">
        <allow send_destination="net.reactivated.Fprint"/>
      </policy>
    </busconfig>
    EOF
  '';

  checker = pkgs.writeShellScript "fprintd-check" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.systemd
      ]
    }
    failures=0

    systemctl is-system-running --wait >/dev/null || true

    check() {
      if eval "$2"; then
        echo "FPRINTD ok: $1"
      else
        echo "FPRINTD FAIL: $1"
        failures=$((failures + 1))
      fi
    }

    check "unit installed" '[ -e /etc/systemd/system/fprintd.service ]'
    check "unit loaded" '[ "$(systemctl show -p LoadState --value fprintd.service)" = loaded ]'
    check "not started at boot" '! systemctl is-active --quiet fprintd.service'
    check "bus name activatable" \
      'busctl call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListActivatableNames | grep -q net.reactivated.Fprint'

    # D-Bus activation, as pam_fprintd does it
    check "activation call answered" \
      'timeout 30 busctl call net.reactivated.Fprint / org.freedesktop.DBus.Peer Ping'
    check "active after activation" 'systemctl is-active --quiet fprintd.service'
    check "bus name owned" \
      'busctl call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s net.reactivated.Fprint | grep -q true'

    # Explicit start
    systemctl stop fprintd.service
    check "inactive after stop" '! systemctl is-active --quiet fprintd.service'
    check "systemctl start succeeds" 'timeout 30 systemctl start fprintd.service'
    check "active after start" 'systemctl is-active --quiet fprintd.service'
    check "state directory created" '[ -d /var/lib/fprint ]'

    if [ "$failures" = 0 ]; then
      echo "FPRINTD PASSED"
    else
      systemctl status --no-pager fprintd.service || true
      echo "FPRINTD FAILED ($failures)"
    fi
    systemctl poweroff --no-block
  '';
in
mkBootTest {
  name = "fprintd";

  configuration = {
    boot.initrd.availableKernelModules = [
      "virtio_pci"
      "virtio_blk"
      "9p"
      "9pnet"
      "9pnet_virtio"
      "overlay"
    ];

    services.fprintd = {
      enable = true;
      package = fakeFprintd;
    };

    systemd.services.fprintd-check = {
      description = "fprintd activation checks";
      after = [ "multi-user.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "exec";
        ExecStart = "${checker}";
        StandardOutput = "journal+console";
        StandardError = "journal+console";
      };
    };
  };

  expectedOutput = [ "FPRINTD PASSED" ];

  timeout = 300;
}
