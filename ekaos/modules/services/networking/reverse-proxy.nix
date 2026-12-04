# Auto-configured reverse proxy from port contracts
# Reads networking.ports.byHostname and generates nginx virtual hosts
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.services.reverseProxy;
  portsByHost = config.networking.ports.byHostname;
  acmeHosts = config.networking.ports.acmeHosts;

  hasVhosts = portsByHost != { };

  acmeCert = hostname: config.security.acme.certs.${hostname};

  # Serves lego's HTTP-01 challenge files on the plain HTTP server, ahead
  # of the redirect to HTTPS
  acmeLocation =
    hostname:
    let
      cert = acmeCert hostname;
    in
    optionalString (cert.dnsProvider == null && cert.webroot != null) ''
      location ^~ /.well-known/acme-challenge/ {
        root ${cert.webroot};
      }
    '';

  mkUpstream =
    contract:
    let
      scheme = if contract.tls.enable then "https" else "http";
    in
    "${scheme}://127.0.0.1:${toString contract.port}";

  grpcPass = contract: "grpc_pass grpc://127.0.0.1:${toString contract.port};";

  proxyPass = contract: ''
    proxy_pass ${mkUpstream contract};
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    ${optionalString (contract.transport == "http2") ''
      proxy_http_version 1.1;
      proxy_set_header Connection "";
    ''}
  '';

  # A path may be served by one gRPC and one other contract, told apart
  # by the request's content type
  splitByTransport = contracts: {
    grpc = filter (c: c.transport == "grpc") contracts;
    other = filter (c: c.transport != "grpc") contracts;
  };

  mkLocationBlock =
    path: contracts:
    let
      inherit (splitByTransport contracts) grpc other;
    in
    ''
      location ${path} {
        ${
          if other == [ ] then
            grpcPass (head grpc)
          else
            ''
              ${optionalString (grpc != [ ]) ''
                if ($http_content_type ~* "^application/grpc") {
                  ${grpcPass (head grpc)}
                }
              ''}
              ${proxyPass (head other)}
            ''
        }
      }
    '';

  mkLocations =
    contracts: concatStringsSep "\n" (mapAttrsToList mkLocationBlock (groupBy (c: c.path) contracts));

  # Contracts that share a hostname and path but cannot share a location
  pathConflicts = concatLists (
    mapAttrsToList (
      hostname: contracts:
      mapAttrsToList (path: cs: {
        inherit hostname path;
        ok =
          let
            inherit (splitByTransport cs) grpc other;
          in
          length grpc <= 1 && length other <= 1;
      }) (groupBy (c: c.path) contracts)
    ) portsByHost
  );

  mkServerBlock =
    hostname: contracts:
    let
      hasAcme = elem hostname acmeHosts;
      anyForceRedirect = any (c: c.tls.forceRedirect) contracts;
    in
    ''
      ${optionalString hasAcme ''
        server {
          listen ${toString cfg.httpsPort} ssl http2;
          server_name ${hostname};

          ssl_certificate ${(acmeCert hostname).directory}/fullchain.pem;
          ssl_certificate_key ${(acmeCert hostname).directory}/key.pem;

          ${mkLocations contracts}
        }
      ''}
      ${
        if hasAcme && anyForceRedirect then
          ''
            server {
              listen ${toString cfg.httpPort};
              server_name ${hostname};

              ${acmeLocation hostname}
              location / {
                return 301 https://$host$request_uri;
              }
            }
          ''
        else
          ''
            server {
              listen ${toString cfg.httpPort};
              server_name ${hostname};

              ${optionalString hasAcme (acmeLocation hostname)}
              ${mkLocations contracts}
            }
          ''
      }
    '';

  nginxConf = pkgs.writeText "reverse-proxy.conf" ''
    daemon off;
    worker_processes auto;
    pid /run/reverse-proxy/nginx.pid;

    error_log stderr;

    events {
      worker_connections 1024;
    }

    http {
      access_log /dev/stdout combined;

      # Temp directories
      client_body_temp_path /tmp/client_body;
      proxy_temp_path /tmp/proxy;
      fastcgi_temp_path /tmp/fastcgi;
      uwsgi_temp_path /tmp/uwsgi;
      scgi_temp_path /tmp/scgi;

      ${cfg.extraHttpConfig}

      ${concatStringsSep "\n\n" (mapAttrsToList mkServerBlock portsByHost)}
    }
  '';

in

{
  options.services.reverseProxy = {
    enable = mkEnableOption "auto-configured reverse proxy from port contracts";

    httpPort = mkOption {
      type = types.port;
      default = 80;
      description = "HTTP listen port for the reverse proxy.";
    };

    httpsPort = mkOption {
      type = types.port;
      default = 443;
      description = "HTTPS listen port for the reverse proxy.";
    };

    description = mkOption {
      type = types.str;
      default = "Reverse Proxy (auto-configured)";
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
      default = "nginx";
      description = "User to run service as.";
    };

    restartPolicy = mkOption {
      type = types.str;
      default = "always";
      description = "Restart policy.";
    };

    systemd = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Systemd-specific options.";
    };

    ports = mkOption {
      type = types.attrsOf (
        types.submodule (import ../../../../services/lib/types.nix { inherit lib; }).portContract
      );
      default = { };
      description = "Port contracts for this service.";
    };

    package = mkOption {
      type = types.package;
      default = pkgs.nginx;
      description = "Nginx package to use for the reverse proxy.";
    };

    extraHttpConfig = mkOption {
      type = types.lines;
      default = "";
      description = "Extra configuration to add to the http block.";
    };
  };

  config = mkIf cfg.enable {
    assertions =
      map (conflict: {
        assertion = conflict.ok;
        message = "services.reverseProxy: several port contracts serve ${conflict.hostname}${conflict.path}; a path takes at most one gRPC and one other contract.";
      }) pathConflicts
      ++ [
        {
          assertion = acmeHosts == [ ] || config.security.acme.enable;
          message = "services.reverseProxy serves hostnames with tls.acme = true, which requires security.acme.enable.";
        }
        {
          assertion = hasVhosts;
          message = "services.reverseProxy is enabled but no services have port contracts with hostnames. Add hostname to at least one service's port contract.";
        }
      ];

    services.reverseProxy = {
      command = "${cfg.package}/bin/nginx";
      args = [
        "-c"
        "${nginxConf}"
      ];

      ports = {
        http = {
          port = cfg.httpPort;
          protocol = "tcp";
          transport = "http";
          openFirewall = true;
        };
      }
      # Deciding on acmeHosts would recurse: it is derived from the port
      # contracts of every service, this one included
      // optionalAttrs config.security.acme.enable {
        https = {
          port = cfg.httpsPort;
          protocol = "tcp";
          transport = "https";
          openFirewall = true;
        };
      };

      systemd = {
        # The placeholder certificates let nginx start before the first
        # issuance
        after = [ "network.target" ] ++ map (h: "acme-selfsigned-${h}.service") acmeHosts;
        wants = map (h: "acme-selfsigned-${h}.service") acmeHosts;
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          RuntimeDirectory = "reverse-proxy";
          # Runs as cfg.user, which cannot bind ports below 1024 by itself
          AmbientCapabilities = "CAP_NET_BIND_SERVICE";
          ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
        };
      };
    };

    security.acme.certs = genAttrs acmeHosts (_: {
      # nginx runs as cfg.user and reads the key itself
      group = mkDefault config.users.users.${cfg.user}.group;
      reloadServices = [ "reverseProxy.service" ];
    });

    # The proxy serves the HTTP-01 challenge, so it must be up before lego
    # runs
    systemd.services = mkIf config.security.acme.enable (
      genAttrs (map (h: "acme-${h}") acmeHosts) (_: {
        after = [ "reverseProxy.service" ];
      })
    );

    # Same account as services.nginx creates
    users.users = optionalAttrs (cfg.user == "nginx") {
      nginx = {
        uid = 60;
        group = "nginx";
        description = "Nginx web server";
        isSystemUser = true;
        homeDirectory = "/var/lib/nginx";
      };
    };

    users.groups = optionalAttrs (cfg.user == "nginx") {
      nginx.gid = 60;
    };

    # Create runtime directories; nginx writes the temp directories as
    # cfg.user
    system.activationScripts.reverseProxy = stringAfter [ "etc" "users" ] ''
      mkdir -p /run/reverse-proxy
      mkdir -p /tmp/client_body /tmp/proxy /tmp/fastcgi /tmp/uwsgi /tmp/scgi
      chown ${cfg.user} /tmp/client_body /tmp/proxy /tmp/fastcgi /tmp/uwsgi /tmp/scgi
    '';

    environment.systemPackages = [ cfg.package ];
  };
}
