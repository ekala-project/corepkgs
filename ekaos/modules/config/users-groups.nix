# User and group management
# Provides declarative user and group configuration
{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.users;

  # User type definition
  userOpts =
    {
      name,
      config,
      ...
    }:
    {
      options = {
        name = mkOption {
          type = types.str;
          description = "The name of the user account. If undefined, the name of the attribute set will be used.";
        };

        uid = mkOption {
          type = types.nullOr types.int;
          default = null;
          description = "The user ID for the user. If null, one is allocated at activation from 1000 up and kept for as long as the account exists (system users need a static one).";
        };

        group = mkOption {
          type = types.str;
          default = "nogroup";
          description = "The user's primary group.";
        };

        extraGroups = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "The user's auxiliary groups.";
        };

        homeDirectory = mkOption {
          type = types.str;
          default = if config.isSystemUser then "/var/empty" else "/home/${config.name}";
          description = "The user's home directory.";
        };

        createHome = mkOption {
          type = types.bool;
          default = !config.isSystemUser;
          description = "Whether to create the home directory if it doesn't exist.";
        };

        shell = mkOption {
          type = types.either types.str types.package;
          default =
            if config.isSystemUser then
              "/run/current-system/sw/bin/nologin"
            else
              "/run/current-system/sw/bin/bash";
          defaultText = literalExpression ''
            if isSystemUser then "/run/current-system/sw/bin/nologin"
            else "/run/current-system/sw/bin/bash"
          '';
          example = literalExpression "pkgs.zsh";
          description = ''
            The user's login shell.

            Can be a string path or a package. Packages are resolved
            to "$${pkg}/bin/$${pkg.meta.mainProgram or pkg.pname or name}".
          '';
          apply =
            v:
            if builtins.isString v then
              v
            else
              let
                name = v.meta.mainProgram or v.pname or (builtins.parseDrvName v.name).name;
              in
              "${v}/bin/${name}";
        };

        description = mkOption {
          type = types.str;
          default = "";
          description = "A short description of the user (GECOS field).";
        };

        isSystemUser = mkOption {
          type = types.bool;
          default = false;
          description = "Whether the user is a system user.";
        };

        isNormalUser = mkOption {
          type = types.bool;
          default = false;
          description = "Whether the user is a normal user (not a system user).";
        };

        hashedPassword = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "The user's hashed password. Use mkpasswd to generate. Written to /etc/shadow on every activation, replacing a password set with passwd(1).";
        };

        initialPassword = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            The user's initial password (plaintext). Only used if hashedPassword is null,
            and only when the account is created: a password changed later is kept.
            WARNING: This is stored in the Nix store, which is world-readable.
          '';
        };

        openssh.authorizedKeys.keys = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "SSH public keys for the user.";
        };
      };

      config = {
        name = mkDefault name;
        isNormalUser = mkDefault (!config.isSystemUser);
        # Normal users should default to "users" group, not "nogroup"
        group = mkIf config.isNormalUser (mkDefault "users");
      };
    };

  # Group type definition
  groupOpts =
    {
      name,
      config,
      ...
    }:
    {
      options = {
        name = mkOption {
          type = types.str;
          description = "The name of the group. If undefined, the name of the attribute set will be used.";
        };

        gid = mkOption {
          type = types.nullOr types.int;
          default = null;
          description = "The group ID. If null, one is allocated at activation from 1000 up and kept for as long as the group exists (a system user's group needs a static one).";
        };

        members = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "The group members.";
        };
      };

      config = {
        name = mkDefault name;
      };
    };

  # Get all users as a list
  users = attrValues cfg.users;
  groups = attrValues cfg.groups;

  # System users (predefined)
  systemUsers = [
    {
      name = "root";
      uid = 0;
      group = "root";
      homeDirectory = "/root";
      shell = "/run/current-system/sw/bin/bash";
      description = "System administrator";
    }
    {
      name = "nobody";
      uid = 65534;
      group = "nogroup";
      homeDirectory = "/var/empty";
      shell = "/run/current-system/sw/bin/nologin";
      description = "Unprivileged account";
      isSystemUser = true;
    }
  ];

  # System groups (predefined)
  systemGroups = [
    {
      name = "root";
      gid = 0;
    }
    {
      name = "wheel";
      gid = 1;
      members = [ ];
    }
    {
      name = "kmem";
      gid = 2;
    }
    {
      name = "tty";
      gid = 3;
    }
    {
      name = "messagebus";
      gid = 4;
    }
    {
      name = "systemd-journal";
      gid = 5;
    }
    {
      name = "disk";
      gid = 6;
    }
    {
      name = "audio";
      gid = 7;
    }
    {
      name = "video";
      gid = 8;
    }
    {
      name = "lp";
      gid = 9;
    }
    {
      name = "uucp";
      gid = 10;
    }
    {
      name = "cdrom";
      gid = 11;
    }
    {
      name = "tape";
      gid = 12;
    }
    {
      name = "dialout";
      gid = 13;
    }
    # Groups systemd's tmpfiles.d snippets and udev rules refer to
    {
      name = "utmp";
      gid = 29;
    }
    {
      name = "input";
      gid = 174;
    }
    {
      name = "kvm";
      gid = 302;
    }
    {
      name = "render";
      gid = 303;
    }
    {
      name = "sgx";
      gid = 304;
    }
    {
      name = "users";
      gid = 100;
    }
    {
      name = "nogroup";
      gid = 65534;
    }
  ];

  # Merge system and user-defined users/groups
  # The built-in users and groups are defined through the options below,
  # so a module's users.users.root or users.groups.wheel merges with them
  allUsers = users;
  allGroups = groups;

  # Built-in values yield to any definition. The user submodule already
  # sets group with mkDefault, so that one needs a higher priority.
  asDefaults =
    entry:
    mapAttrs (k: v: if k == "group" then mkOverride 900 v else mkDefault v) (
      removeAttrs entry [ "name" ]
    );
  builtinsOf = entries: listToAttrs (map (e: nameValuePair e.name (asDefaults e)) entries);

  # Ids. /etc/passwd and /etc/group are generated at activation by
  # update-users-groups.py, which keeps the allocation state on disk, so
  # normal users and other groups without a static id are numbered there
  # and keep their number across generations. System accounts still need
  # a static one (modules take theirs from ids.uids/ids.gids): a service's
  # files are often created before activation, e.g. in an image.

  # Groups that are a system user's primary group: these hold the
  # service's files too, so they need a static id like the user
  systemGroupNames = unique (map (u: u.group) (filter (u: u.isSystemUser) allUsers));

  missingUid = filter (u: u.uid == null && u.isSystemUser) allUsers;
  missingGid = filter (g: g.gid == null && elem g.name systemGroupNames) allGroups;
  missingIdMessages =
    map (
      u: "users.users.${u.name} is a system user without a uid; set uid, or add it to ids.uids"
    ) missingUid
    ++ map (
      g: "users.groups.${g.name} is a system user's group without a gid; set gid, or add it to ids.gids"
    ) missingGid;
  # Ids known at evaluation time; the others are resolved at activation
  staticIdUsers = filter (u: u.uid != null) allUsers;
  staticIdGroups = filter (g: g.gid != null) allGroups;

  # For the activation snippets below: a static id, or a lookup in the
  # /etc/passwd that update-users-groups has just written
  id = "${pkgs.coreutils}/bin/id";
  uidOf =
    user: if user.uid != null then toString user.uid else "\"$(${id} -u ${escapeShellArg user.name})\"";
  primaryGid =
    user:
    let
      group = findFirst (g: g.name == user.group) null allGroups;
    in
    if group != null && group.gid != null then
      toString group.gid
    else
      "\"$(${id} -g ${escapeShellArg user.name})\"";

  duplicates =
    idOf: entries:
    let
      byId = groupBy (e: toString (idOf e)) entries;
    in
    filterAttrs (_: es: length es > 1) byId;
  duplicateMessages =
    kind: dups:
    mapAttrsToList (
      id: es: "${kind} ${concatMapStringsSep ", " (e: e.name) es} share the id ${id}"
    ) dups;

  # The declarative accounts, for update-users-groups.py
  spec = pkgs.writeText "users-groups.json" (
    builtins.toJSON {
      inherit (cfg) mutableUsers;
      users = map (user: {
        inherit (user)
          name
          uid
          group
          description
          shell
          hashedPassword
          initialPassword
          createHome
          ;
        home = user.homeDirectory;
      }) allUsers;
      groups = map (group: {
        inherit (group) name gid;
        members = unique (
          group.members ++ map (user: user.name) (filter (user: elem group.name user.extraGroups) allUsers)
        );
      }) allGroups;
    }
  );

  updateUsersGroups = pkgs.writeShellScript "update-users-groups" ''
    export OPENSSL=${pkgs.openssl}/bin/openssl
    exec ${pkgs.python3Minimal}/bin/python3 -I ${./update-users-groups.py} "$@"
  '';

  # Generate SSH authorized_keys setup
  setupSSHKeys = concatMapStringsSep "\n" (
    user:
    let
      keys = user.openssh.authorizedKeys.keys or [ ];
      uid = toString (uidOf user);
      gid = toString (primaryGid user);
    in
    optionalString (keys != [ ]) ''
      if [ ! -d "${user.homeDirectory}/.ssh" ]; then
        mkdir -p "${user.homeDirectory}/.ssh"
        chmod 0700 "${user.homeDirectory}/.ssh"
      fi
      cat > "${user.homeDirectory}/.ssh/authorized_keys" <<'EOF'
      ${concatStringsSep "\n" keys}
      EOF
      chmod 0600 "${user.homeDirectory}/.ssh/authorized_keys"
      chown -R ${uid}:${gid} "${user.homeDirectory}/.ssh"
    ''
  ) allUsers;

in

{
  options = {
    users.users = mkOption {
      type = types.attrsOf (types.submodule userOpts);
      default = { };
      description = ''
        User account configuration.

        This option defines the user accounts on the system.
      '';
      example = literalExpression ''
        {
          alice = {
            isNormalUser = true;
            homeDirectory = "/home/alice";
            description = "Alice User";
            extraGroups = [ "wheel" ];
            hashedPassword = "$6$rounds=656000$...";
          };
        }
      '';
    };

    users.groups = mkOption {
      type = types.attrsOf (types.submodule groupOpts);
      default = { };
      description = ''
        Group configuration.

        This option defines the groups on the system.
      '';
      example = literalExpression ''
        {
          developers = {
            gid = 1001;
            members = [ "alice" "bob" ];
          };
        }
      '';
    };

    users.mutableUsers = mkOption {
      type = types.bool;
      default = true;
      description = ''
        If true, accounts and group members added imperatively (useradd,
        groupadd, usermod -aG, ...) are kept across activations. If false,
        /etc/passwd and /etc/group contain only the declared accounts and
        group members.

        Either way, ids allocated to accounts without a static one are
        recorded in /var/lib/ekaos and kept, password hashes set with
        passwd(1) are kept unless hashedPassword is set, and
        initialPassword is only used when an account is first created.
      '';
    };

    system.build.updateUsersGroups = mkOption {
      type = types.package;
      internal = true;
      readOnly = true;
      description = "The script that writes the account files at activation.";
    };

    system.build.usersGroupsSpec = mkOption {
      type = types.package;
      internal = true;
      readOnly = true;
      description = "The declarative accounts, as passed to {option}`system.build.updateUsersGroups`.";
    };

    users.defaultUserShell = mkOption {
      type = types.either types.str types.package;
      default = "/run/current-system/sw/bin/bash";
      example = literalExpression "pkgs.zsh";
      description = "The default shell for user accounts.";
      apply =
        v:
        if builtins.isString v then
          v
        else
          let
            name = v.meta.mainProgram or v.pname or (builtins.parseDrvName v.name).name;
          in
          "${v}/bin/${name}";
    };
  };

  config = {
    users.users = builtinsOf systemUsers;
    users.groups = builtinsOf systemGroups;

    system.build = {
      inherit updateUsersGroups;
      usersGroupsSpec = spec;
    };

    assertions =
      map
        (message: {
          assertion = false;
          inherit message;
        })
        (
          missingIdMessages
          ++ duplicateMessages "users" (duplicates (u: u.uid) staticIdUsers)
          ++ duplicateMessages "groups" (duplicates (g: g.gid) staticIdGroups)
        );

    # /etc/passwd, /etc/group and /etc/shadow are written at activation
    # (see the users activation script), not taken from /etc/static
    environment.etc = {
      # Create /etc/login.defs for shadow suite
      "login.defs".text = ''
        # Login configuration
        MAIL_DIR /var/mail
        UMASK 022
        PASS_MAX_DAYS 99999
        PASS_MIN_DAYS 0
        PASS_MIN_LEN 5
        PASS_WARN_AGE 7
        UID_MIN 1000
        UID_MAX 60000
        GID_MIN 1000
        GID_MAX 60000
        SYS_UID_MIN 100
        SYS_UID_MAX 999
        SYS_GID_MIN 100
        SYS_GID_MAX 999
        CREATE_HOME yes
        USERGROUPS_ENAB yes
        ENCRYPT_METHOD SHA512
      '';
    };

    # Activation script to write the account files, create home
    # directories and set up SSH keys
    system.activationScripts.users = stringAfter [ "etc" ] ''
      echo "Setting up user accounts..."

      # Write /etc/passwd, /etc/group and /etc/shadow, keeping ids,
      # passwords and (with mutableUsers) imperative accounts, and create
      # home directories
      ${updateUsersGroups} ${spec}

      # Set up SSH authorized keys
      ${setupSSHKeys}

      # Ensure /var/empty exists for system users
      mkdir -p /var/empty
      chmod 0555 /var/empty

      # Ensure /root exists
      mkdir -p /root
      chmod 0700 /root
    '';

    # Add shadow package for user/group management tools
    # su is in its own output; it needs to be setuid for non-root users
    environment.systemPackages = [
      pkgs.shadow
      pkgs.shadow.su
    ];
    security.wrappers.su = {
      source = "${pkgs.shadow.su}/bin/su";
      owner = "root";
      group = "root";
      setuid = true;
      permissions = "u+rx,g+x,o+x";
    };

    # Register default login shells
    environment.shells = [
      "/run/current-system/sw/bin/bash"
      "/run/current-system/sw/bin/nologin"
    ];
  };
}
