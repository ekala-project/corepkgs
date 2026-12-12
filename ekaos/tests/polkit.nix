# polkit test - polkitd is D-Bus activated and answers authorization checks

{ pkgs, ... }:

{
  name = "polkit";

  meta = {
    description = "Test polkitd activation, admin rules and pkcheck";
    timeout = 300;
  };

  nodes = {
    machine =
      { pkgs, ... }:
      {
        virtualisation.enable = true;

        security.polkit.enable = true;
        security.polkit.extraConfig = ''
          polkit.addRule(function(action, subject) {
            if (action.id == "org.freedesktop.policykit.exec" && subject.user == "alice")
              return polkit.Result.YES;
          });
        '';

        users.users.alice = {
          isNormalUser = true;
          homeDirectory = "/home/alice";
        };
        users.users.bob = {
          isNormalUser = true;
          homeDirectory = "/home/bob";
        };

        environment.systemPackages = [ pkgs.util-linux ];
      };
  };

  testScript = ''
    machine.start()
    machine.wait_for_unit("multi-user.target")

    machine.succeed("getent passwd polkituser | grep -q ':28:28:'")
    machine.succeed("grep -q unix-group:wheel /etc/polkit-1/rules.d/10-ekaos.rules")
    machine.succeed("test -f /run/current-system/sw/share/polkit-1/actions/org.freedesktop.policykit.policy")
    machine.succeed("test -u /run/wrappers/bin/polkit-agent-helper-1")
    machine.succeed("test -f /etc/pam.d/polkit-1")

    # D-Bus activation starts polkit.service, running as polkituser
    machine.succeed("busctl introspect org.freedesktop.PolicyKit1 /org/freedesktop/PolicyKit1/Authority")
    machine.wait_for_unit("polkit.service")
    machine.succeed("test \"$(systemctl show -p User --value polkit.service)\" = polkituser")
    machine.succeed("pkaction --action-id org.freedesktop.policykit.exec")

    # alice is allowed by the extra rule; bob is not (no agent, so no prompt)
    machine.succeed("runuser -u alice -- sh -c 'pkcheck --action-id org.freedesktop.policykit.exec --process $$'")
    machine.fail("runuser -u bob -- sh -c 'pkcheck --action-id org.freedesktop.policykit.exec --process $$'")

    machine.shutdown()
  '';
}
