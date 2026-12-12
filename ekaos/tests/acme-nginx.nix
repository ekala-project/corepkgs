# security.acme with nginx, without an ACME server
#
# Checks the parts that must work before the first issuance: the
# placeholder certificate lets nginx start with TLS, the renewal service
# and timer exist, and the HTTP-01 challenge is served over plain HTTP
# while everything else is redirected to HTTPS.
#
# Issuance itself needs an ACME test CA (pebble), which is not packaged.

{ pkgs, ... }:

let
  host = "web.example.test";
  certDir = "/var/lib/acme/${host}";
  challengeDir = "/var/lib/acme/acme-challenge/.well-known/acme-challenge";
in
{
  name = "acme-nginx";

  meta = {
    description = "Test the ACME placeholder certificate, renewal units and nginx challenge serving";
    timeout = 600;
  };

  nodes = {
    machine =
      { pkgs, ... }:
      {
        virtualisation.enable = true;

        environment.systemPackages = [
          pkgs.curl
          pkgs.openssl
        ];

        networking.extraHosts = "127.0.0.1 ${host} www.${host}";

        security.acme = {
          enable = true;
          acceptTerms = true;
          email = "admin@example.test";
          # Nothing listens here, so ordering fails quickly
          server = "https://127.0.0.1:1/directory";
        };

        services.nginx = {
          enable = true;
          virtualHosts.${host} = {
            serverAliases = [ "www.${host}" ];
            enableACME = true;
            forceSSL = true;
            root = pkgs.writeTextDir "index.html" "hello from ekaos";
          };
        };
      };
  };

  testScript = ''
    machine.start()
    machine.wait_for_unit("multi-user.target")

    with subtest("placeholder certificate lets nginx start"):
        machine.wait_for_unit("acme-selfsigned-${host}.service")
        machine.wait_for_unit("nginx.service")
        machine.wait_for_open_port(443)
        machine.succeed("test -f ${certDir}/fullchain.pem")
        machine.succeed("test -f ${certDir}/chain.pem")
        machine.succeed("test -L ${certDir}/cert.pem")
        machine.succeed("stat -c '%U:%G %a' ${certDir}/key.pem | grep -x 'acme:nginx 640'")
        machine.succeed(
            "openssl x509 -in ${certDir}/fullchain.pem -noout -ext subjectAltName"
            " | grep 'DNS:www.${host}'"
        )
        machine.succeed("curl -sfk https://${host}/ | grep 'hello from ekaos'")

    with subtest("renewal runs after nginx and is scheduled"):
        machine.succeed("systemctl is-active acme-${host}.timer")
        # There is no ACME server, so ordering fails, after creating the
        # challenge directory
        machine.wait_until_succeeds("systemctl is-failed acme-${host}.service")
        machine.succeed("stat -c %U ${challengeDir} | grep -x acme")

    with subtest("challenge is served over HTTP, the rest redirected"):
        machine.succeed("echo probe-token > ${challengeDir}/probe")
        machine.succeed(
            "curl -sf http://${host}/.well-known/acme-challenge/probe | grep -x probe-token"
        )
        machine.succeed(
            "curl -s -o /dev/null -w '%{http_code}' http://${host}/ | grep -x 301"
        )

    machine.shutdown()
  '';
}
