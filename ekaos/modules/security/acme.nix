# ACME certificate management module
#
# Obtains and renews certificates with lego, following the design of
# NixOS's security.acme, simplified. Each certificate <name> gets:
#
#   acme-selfsigned-<name>.service  root oneshot that installs a self-signed
#                                   placeholder until a real certificate
#                                   exists, so TLS servers can start before
#                                   the first issuance. Web servers order
#                                   themselves after it.
#   acme-<name>.service             orders or renews the certificate as the
#                                   acme user, installs it and reloads
#                                   reloadServices. Web servers serving the
#                                   HTTP-01 challenge order it after
#                                   themselves.
#   acme-<name>.timer               runs acme-<name>.service daily.
#
# The files consumers use are in /var/lib/acme/<name>/ (`directory`):
# fullchain.pem, key.pem, chain.pem and cert.pem (a link to fullchain.pem).
# lego's own state is in /var/lib/acme/.lego/<name>/.
#
# Hostnames declared in port contracts with tls.acme = true get a
# certificate automatically.
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.security.acme;
  acmeHosts = config.networking.ports.acmeHosts or [ ];

  systemctl = "${config.systemd.package}/bin/systemctl";

  certOpts =
    { name, ... }:
    {
      options = {
        domain = mkOption {
          type = types.str;
          default = name;
          description = "Primary domain name of the certificate. Defaults to the attribute name.";
        };

        extraDomainNames = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Additional domain names (SANs) for this certificate.";
        };

        webroot = mkOption {
          type = types.nullOr types.str;
          default = cfg.defaults.webroot;
          defaultText = literalExpression "config.security.acme.defaults.webroot";
          description = ''
            Webroot for the HTTP-01 challenge. lego writes the challenge
            files to `<webroot>/.well-known/acme-challenge/`, which a web
            server must serve on port 80. Ignored when dnsProvider is set.
          '';
        };

        dnsProvider = mkOption {
          type = types.nullOr types.str;
          default = cfg.defaults.dnsProvider;
          defaultText = literalExpression "config.security.acme.defaults.dnsProvider";
          example = "cloudflare";
          description = "lego DNS provider for the DNS-01 challenge. Takes precedence over webroot.";
        };

        environmentFile = mkOption {
          type = types.nullOr types.str;
          default = cfg.defaults.environmentFile;
          defaultText = literalExpression "config.security.acme.defaults.environmentFile";
          example = "/var/lib/secrets/acme-cloudflare.env";
          description = ''
            File of environment variables passed to lego, such as the
            credentials of the DNS provider.
          '';
        };

        group = mkOption {
          type = types.str;
          default = "acme";
          description = ''
            Group that owns the certificate files, so the services that use
            them can read the private key.
          '';
        };

        reloadServices = mkOption {
          type = types.listOf types.str;
          default = [ ];
          example = [ "nginx.service" ];
          description = "Units to reload (or restart) after the certificate changes.";
        };

        directory = mkOption {
          type = types.str;
          readOnly = true;
          default = "${cfg.certDir}/${name}";
          description = ''
            Directory containing fullchain.pem, key.pem, chain.pem and
            cert.pem for this certificate.
          '';
        };
      };
    };

  allDomains = data: [ data.domain ] ++ data.extraDomainNames;

  legoArgs =
    name: data:
    [
      "--accept-tos"
      "--email"
      cfg.email
      "--server"
      cfg.server
      "--path"
      "${cfg.certDir}/.lego/${name}"
      "--cert.name"
      name
    ]
    ++ concatMap (d: [
      "--domains"
      d
    ]) (allDomains data)
    ++ (
      if data.dnsProvider != null then
        [
          "--dns"
          data.dnsProvider
        ]
      else if data.webroot != null then
        [
          "--http"
          "--http.webroot"
          data.webroot
        ]
      else
        [ "--http" ]
    )
    ++ [
      "--renew-days"
      (toString cfg.renewDays)
      "--no-random-sleep"
      "--force-cert-domains"
    ];

  mkSelfsignedService =
    name: data:
    let
      dir = data.directory;
      san = concatMapStringsSep "," (d: "DNS:${d}") (allDomains data);
    in
    {
      description = "Install a placeholder certificate for ${name}";
      wantedBy = [ "multi-user.target" ];
      # Ordering and renewal start once the placeholder is in place, without
      # holding up multi-user.target
      wants = [ "acme-${name}.service" ];
      before = [ "acme-${name}.service" ];
      path = [
        pkgs.coreutils
        pkgs.openssl
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        set -euo pipefail
        install -d -m 0755 -o root -g root ${cfg.certDir}
        install -d -m 0750 -o acme -g ${data.group} ${dir}
        if [ ! -e ${dir}/fullchain.pem ]; then
          tmp=$(mktemp -d)
          trap 'rm -rf "$tmp"' EXIT
          openssl req -x509 -nodes -days 3650 \
            -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
            -subj ${escapeShellArg "/CN=${data.domain}"} \
            -addext ${escapeShellArg "subjectAltName=${san}"} \
            -keyout "$tmp/key.pem" -out "$tmp/fullchain.pem"
          install -m 0640 -o acme -g ${data.group} "$tmp/key.pem" ${dir}/key.pem
          install -m 0640 -o acme -g ${data.group} "$tmp/fullchain.pem" ${dir}/chain.pem
          install -m 0640 -o acme -g ${data.group} "$tmp/fullchain.pem" ${dir}/fullchain.pem
          ln -sfn fullchain.pem ${dir}/cert.pem
        fi
      '';
    };

  mkRenewService =
    name: data:
    let
      dir = data.directory;
      state = "${cfg.certDir}/.lego/${name}";
      issued = "${state}/certificates/${name}";
      httpWebroot = data.dnsProvider == null && data.webroot != null;

      # Runs as root before lego: the directories lego (as acme) writes into
      setup = pkgs.writeShellScript "acme-${name}-setup" ''
        set -euo pipefail
        install -d -m 0755 -o root -g root ${cfg.certDir}
        install -d -m 0700 -o acme -g acme ${cfg.certDir}/.lego ${state}
        install -d -m 0750 -o acme -g ${data.group} ${dir}
        ${optionalString httpWebroot ''
          install -d -m 0755 -o acme -g acme ${data.webroot}/.well-known/acme-challenge
        ''}
      '';

      # Runs as root after a successful run
      reload = pkgs.writeShellScript "acme-${name}-reload" ''
        if [ -e ${dir}/renewed ]; then
          rm -f ${dir}/renewed
          ${optionalString (data.reloadServices != [ ]) ''
            ${systemctl} --no-block try-reload-or-restart ${escapeShellArgs data.reloadServices}
          ''}
        fi
      '';
    in
    {
      description = "Order or renew the ACME certificate for ${name}";
      after = [
        "network-online.target"
        "nss-lookup.target"
        "acme-selfsigned-${name}.service"
      ];
      wants = [
        "network-online.target"
        "acme-selfsigned-${name}.service"
      ];
      path = [
        pkgs.lego
        pkgs.coreutils
        pkgs.diffutils
      ];
      serviceConfig = {
        Type = "oneshot";
        User = "acme";
        Group = data.group;
        UMask = "0022";
        ExecStartPre = "+${setup}";
        ExecStartPost = "+${reload}";
      }
      // optionalAttrs (data.environmentFile != null) {
        EnvironmentFile = data.environmentFile;
      };
      script = ''
        set -euo pipefail

        # Obtains the certificate, or renews it when due or when the
        # domains changed
        lego run ${escapeShellArgs (legoArgs name data)}

        # Install a new certificate in place of the placeholder or the
        # previous one
        if ! cmp -s ${issued}.crt ${dir}/fullchain.pem; then
          echo "Installing new certificate for ${name}"
          install -m 0640 ${issued}.key ${dir}/key.pem.tmp
          install -m 0640 ${issued}.issuer.crt ${dir}/chain.pem.tmp
          install -m 0640 ${issued}.crt ${dir}/fullchain.pem.tmp
          mv -f ${dir}/key.pem.tmp ${dir}/key.pem
          mv -f ${dir}/chain.pem.tmp ${dir}/chain.pem
          mv -f ${dir}/fullchain.pem.tmp ${dir}/fullchain.pem
          ln -sfn fullchain.pem ${dir}/cert.pem
          touch ${dir}/renewed
        fi
      '';
    };

  mkRenewTimer = name: data: {
    description = "Renew the ACME certificate for ${name}";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = "yes";
      RandomizedDelaySec = "1h";
      FixedRandomDelay = "yes";
    };
  };

in

{
  options.security.acme = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to enable automatic ACME certificate management.
        When enabled, certificates are automatically requested for
        hostnames declared in port contracts with tls.acme = true.
      '';
    };

    email = mkOption {
      type = types.str;
      example = "admin@example.com";
      description = ''
        Email address for ACME account registration.
        Used for expiry notifications.
      '';
    };

    acceptTerms = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to accept the ACME server's terms of service.
        Must be set to true for certificate provisioning to work.
      '';
    };

    server = mkOption {
      type = types.str;
      default = "https://acme-v02.api.letsencrypt.org/directory";
      example = "https://acme-staging-v02.api.letsencrypt.org/directory";
      description = ''
        ACME server URL. Use the staging server for testing.
      '';
    };

    certDir = mkOption {
      type = types.str;
      default = "/var/lib/acme";
      description = "Base directory for certificate storage.";
    };

    renewDays = mkOption {
      type = types.ints.positive;
      default = 30;
      description = "Renew a certificate once fewer than this many days of validity remain.";
    };

    defaults = {
      webroot = mkOption {
        type = types.nullOr types.str;
        default = "/var/lib/acme/acme-challenge";
        description = "Default webroot for HTTP-01 challenges.";
      };

      dnsProvider = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "cloudflare";
        description = "Default DNS provider for DNS-01 challenges.";
      };

      environmentFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Default environment file passed to lego.";
      };
    };

    certs = mkOption {
      type = types.attrsOf (types.submodule certOpts);
      default = { };
      description = ''
        Certificates to manage, by name.
        Hostnames from port contracts with tls.acme = true are
        automatically added with default settings.
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.acceptTerms;
        message = "security.acme.acceptTerms must be true to use ACME certificates.";
      }
      {
        assertion = cfg.email != "";
        message = "security.acme.email must be set for ACME registration.";
      }
    ];

    # Auto-populate certs from port contracts
    security.acme.certs = genAttrs acmeHosts (_: { });

    users.users.acme = {
      uid = config.ids.uids.acme;
      group = "acme";
      description = "ACME certificate management";
      isSystemUser = true;
      homeDirectory = cfg.certDir;
    };

    users.groups.acme.gid = config.ids.gids.acme;

    # For manual inspection; the services put lego on their own PATH
    environment.systemPackages = [ pkgs.lego ];

    systemd.services = mkMerge (
      mapAttrsToList (name: data: {
        "acme-selfsigned-${name}" = mkSelfsignedService name data;
        "acme-${name}" = mkRenewService name data;
      }) cfg.certs
    );

    systemd.timers = mapAttrs' (
      name: data: nameValuePair "acme-${name}" (mkRenewTimer name data)
    ) cfg.certs;
  };
}
