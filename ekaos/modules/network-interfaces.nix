# Network interface configuration
# Handles interface-specific settings like static IPs, DHCP per-interface
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.networking;

  # ip-route(8) style route options, as NixOS accepts them, mapped to their
  # systemd.network(5) [Route] keys.
  routeOptionKeys = {
    metric = "Metric";
    table = "Table";
    src = "PreferredSource";
    scope = "Scope";
    protocol = "Protocol";
    mtu = "MTUBytes";
    advmss = "TCPAdvertisedMaximumSegmentSize";
    initcwnd = "InitialCongestionWindow";
    initrwnd = "InitialAdvertisedReceiveWindow";
    quickack = "QuickAck";
    fastopen_no_cookie = "FastOpenNoCookie";
    onlink = "GatewayOnLink";
  };

  routeOpts =
    v:
    types.submodule {
      options = {
        address = mkOption {
          type = types.str;
          example = if v == 4 then "10.0.0.0" else "2001:db8::";
          description = "Destination network address.";
        };
        prefixLength = mkOption {
          type = types.ints.between 0 (if v == 4 then 32 else 128);
          example = if v == 4 then 24 else 64;
          description = "Destination prefix length.";
        };
        via = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = if v == 4 then "10.0.0.1" else "2001:db8::1";
          description = ''
            Gateway to route through. Without one the route is on-link:
            the destination is reached directly on this interface.
          '';
        };
        type = mkOption {
          type = types.nullOr (
            types.enum [
              "unicast"
              "local"
              "broadcast"
              "multicast"
              "anycast"
              "blackhole"
              "unreachable"
              "prohibit"
              "throw"
              "nat"
              "xresolve"
            ]
          );
          default = null;
          description = "Route type; null leaves it to systemd-networkd (unicast).";
        };
        options = mkOption {
          type = types.attrsOf types.str;
          default = { };
          example = {
            metric = "100";
            table = "200";
          };
          description = ''
            Extra route attributes, named as in ip-route(8). Supported:
            ${concatStringsSep ", " (attrNames routeOptionKeys)}.
            `onlink` is a flag; its value is ignored.
          '';
        };
      };
    };

  # Interface configuration type
  interfaceOpts =
    { name, ... }:
    {
      options = {
        ipv4.addresses = mkOption {
          type = types.listOf (
            types.submodule {
              options = {
                address = mkOption {
                  type = types.str;
                  example = "192.168.1.100";
                  description = "IPv4 address";
                };
                prefixLength = mkOption {
                  type = types.ints.between 0 32;
                  example = 24;
                  description = "Subnet prefix length (CIDR notation)";
                };
              };
            }
          );
          default = [ ];
          description = ''
            List of IPv4 addresses to assign to this interface.

            Each address should include a prefix length for the subnet.
          '';
        };

        ipv4.routes = mkOption {
          type = types.listOf (routeOpts 4);
          default = [ ];
          example = [
            {
              address = "10.0.0.0";
              prefixLength = 16;
              via = "192.168.1.1";
            }
          ];
          description = "Static IPv4 routes added when this interface is configured.";
        };

        ipv6.routes = mkOption {
          type = types.listOf (routeOpts 6);
          default = [ ];
          example = [
            {
              address = "2001:db8:1::";
              prefixLength = 48;
              via = "fe80::1";
            }
          ];
          description = "Static IPv6 routes added when this interface is configured.";
        };

        ipv6.addresses = mkOption {
          type = types.listOf (
            types.submodule {
              options = {
                address = mkOption {
                  type = types.str;
                  example = "2001:db8::1";
                  description = "IPv6 address";
                };
                prefixLength = mkOption {
                  type = types.ints.between 0 128;
                  example = 64;
                  description = "Subnet prefix length (CIDR notation)";
                };
              };
            }
          );
          default = [ ];
          description = ''
            List of IPv6 addresses to assign to this interface.

            Each address should include a prefix length for the subnet.
          '';
        };

        useDHCP = mkOption {
          type = types.nullOr types.bool;
          default = null;
          example = false;
          description = ''
            Whether to use DHCP on this interface.

            If null, inherits from networking.useDHCP.
            If true, enables DHCP for this interface.
            If false, disables DHCP for this interface.
          '';
        };

        mtu = mkOption {
          type = types.nullOr types.ints.positive;
          default = null;
          example = 9000;
          description = ''
            Maximum Transmission Unit (MTU) size for this interface.

            Commonly used values:
            - 1500: Standard Ethernet
            - 9000: Jumbo frames
          '';
        };
      };
    };

  mkRouteSection =
    route:
    let
      optionLines = mapAttrsToList (
        k: v: if k == "onlink" then "GatewayOnLink=yes" else "${routeOptionKeys.${k}}=${v}"
      ) route.options;
    in
    concatStringsSep "\n" (
      [
        "[Route]"
        "Destination=${route.address}/${toString route.prefixLength}"
      ]
      ++ optional (route.via != null) "Gateway=${route.via}"
      ++ optional (route.type != null) "Type=${route.type}"
      ++ optionLines
    );

  allRoutes = concatMap (icfg: icfg.ipv4.routes ++ icfg.ipv6.routes) (attrValues cfg.interfaces);
  unknownRouteOptions = unique (
    concatMap (r: filter (k: !(routeOptionKeys ? ${k})) (attrNames r.options)) allRoutes
  );

  # Generate systemd-networkd .network file content
  mkNetworkUnit =
    iface: icfg:
    let
      useDHCP = if icfg.useDHCP != null then icfg.useDHCP else cfg.useDHCP;
      hasStaticAddrs = icfg.ipv4.addresses != [ ] || icfg.ipv6.addresses != [ ];
    in
    ''
      [Match]
      Name=${iface}

      [Network]
      ${optionalString useDHCP "DHCP=yes"}
      ${concatMapStringsSep "\n" (
        addr: "Address=${addr.address}/${toString addr.prefixLength}"
      ) icfg.ipv4.addresses}
      ${concatMapStringsSep "\n" (
        addr: "Address=${addr.address}/${toString addr.prefixLength}"
      ) icfg.ipv6.addresses}
      ${optionalString (cfg.defaultGateway != null && hasStaticAddrs) "Gateway=${cfg.defaultGateway}"}
      ${optionalString (cfg.defaultGateway6 != null && hasStaticAddrs) "Gateway=${cfg.defaultGateway6}"}

      [Link]
      ${optionalString (icfg.mtu != null) "MTUBytes=${toString icfg.mtu}"}
      RequiredForOnline=no

      ${concatMapStringsSep "\n\n" mkRouteSection (icfg.ipv4.routes ++ icfg.ipv6.routes)}
    '';

  # Only generate configs for interfaces that have been explicitly configured
  configuredInterfaces = filterAttrs (
    name: icfg:
    icfg.ipv4.addresses != [ ]
    || icfg.ipv6.addresses != [ ]
    || icfg.ipv4.routes != [ ]
    || icfg.ipv6.routes != [ ]
    || icfg.useDHCP != null
    || icfg.mtu != null
  ) cfg.interfaces;

in

{
  options = {
    networking.interfaces = mkOption {
      type = types.attrsOf (types.submodule interfaceOpts);
      default = { };
      example = literalExpression ''
        {
          eth0 = {
            ipv4.addresses = [
              { address = "192.168.1.100"; prefixLength = 24; }
            ];
            useDHCP = false;
          };
          eth1 = {
            useDHCP = true;
          };
        }
      '';
      description = ''
        Configuration for network interfaces.

        Each attribute defines settings for a specific interface.
        Interfaces can have static IP addresses, use DHCP, or both.
      '';
    };
  };

  config = mkIf (configuredInterfaces != { }) {
    assertions = [
      {
        assertion = unknownRouteOptions == [ ];
        message = ''
          networking.interfaces.<name>.ipv{4,6}.routes: unsupported route
          options: ${concatStringsSep ", " unknownRouteOptions}. Supported:
          ${concatStringsSep ", " (attrNames routeOptionKeys)}.
        '';
      }
    ];

    # Generate systemd-networkd .network files
    environment.etc = mkMerge [
      # Network configuration files
      (listToAttrs (
        mapAttrsToList (
          iface: icfg:
          nameValuePair "systemd/network/50-${iface}.network" {
            text = mkNetworkUnit iface icfg;
          }
        ) configuredInterfaces
      ))

      # Symlink systemd-networkd service from systemd package
      # Units live under example/ in the systemd package (moved from lib/ during build)
      {
        "systemd/system/systemd-networkd.service".source =
          "${config.systemd.package}/example/systemd/system/systemd-networkd.service";
      }
    ];

    # systemd-networkd runs as this user (User= in its unit)
    users.users.systemd-network = {
      isSystemUser = true;
      uid = 152;
      group = "systemd-network";
      description = "systemd Network Management";
    };
    users.groups.systemd-network.gid = 152;

    # Enable systemd-networkd
    systemd.install.system."systemd-networkd.service".wantedBy = [ "multi-user.target" ];
  };
}
