# Generate /etc/passwd, /etc/group and /etc/shadow at activation time.
#
# Usage: update-users-groups <spec.json>
#
# Modelled on NixOS's update-users-groups.pl. The declarative accounts
# come from the spec; the account files on disk and the allocation state
# in /var/lib/ekaos supply everything a generation cannot know:
#
#   - Ids. An account without a static id keeps the one it already has
#     (in /etc/passwd or /etc/group, else in uid-map / gid-map). A new
#     account gets the lowest free id that was never handed out before,
#     so adding or removing an account never renumbers another one, and
#     a removed account's id is not given to someone else.
#   - Passwords. hashedPassword always wins. Otherwise an existing hash
#     is kept, so passwd(1) changes survive activation; initialPassword
#     is only hashed in when the account is first created.
#   - Imperative accounts. With mutableUsers, accounts (and group
#     members) added with useradd and friends are kept; accounts that an
#     earlier generation declared and this one drops are removed.
#     Without mutableUsers only the declared accounts are written.
#
# Environment:
#   EKAOS_USERS_ROOT  prefix for every path (default: the real root);
#                     used to run against a scratch tree in tests
#   OPENSSL           openssl binary used to hash initialPassword

import json
import os
import subprocess
import sys
import tempfile

ROOT = os.environ.get("EKAOS_USERS_ROOT", "")
OPENSSL = os.environ.get("OPENSSL", "openssl")
STATE_DIR = "/var/lib/ekaos"

# Ranges for automatically allocated ids (NixOS's). System accounts need
# a static id, which the module asserts.
ID_MIN = 1000
ID_MAX = 29999


def path(p):
    return ROOT + p


def log(msg):
    print(f"users: {msg}", file=sys.stderr)


def read_lines(p):
    try:
        with open(path(p)) as f:
            return [line for line in f.read().split("\n") if line.strip()]
    except FileNotFoundError:
        return None


def read_json(p):
    try:
        with open(path(p)) as f:
            return json.load(f)
    except FileNotFoundError:
        return None


def parse(p, fields):
    """Parse a colon-separated account file into an ordered name -> fields dict."""
    lines = read_lines(p)
    if lines is None:
        return None
    entries = {}
    for line in lines:
        parts = line.split(":")
        if len(parts) < fields:
            parts += [""] * (fields - len(parts))
        entries.setdefault(parts[0], parts)
    return entries


def write_file(p, content, mode):
    """Atomically replace a file: write a sibling temporary, fsync, rename."""
    target = path(p)
    directory = os.path.dirname(target)
    os.makedirs(directory, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=directory, prefix="." + os.path.basename(target) + ".")
    try:
        os.fchmod(fd, mode)
        with os.fdopen(fd, "w") as f:
            f.write(content)
            f.flush()
            os.fsync(f.fileno())
        os.rename(tmp, target)
    except BaseException:
        try:
            os.unlink(tmp)
        except FileNotFoundError:
            pass
        raise


def write_json(p, data, mode=0o644):
    write_file(p, json.dumps(data, indent=2, sort_keys=True) + "\n", mode)


def hash_password(plain):
    return subprocess.run(
        [OPENSSL, "passwd", "-6", "-stdin"],
        input=plain,
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()


class Allocator:
    """Hands out ids, preferring the one an account already had."""

    def __init__(self, kind, id_map):
        self.kind = kind
        self.map = id_map
        self.used = set()
        # Every id ever handed out, so a removed account's id stays retired
        self.retired = set(id_map.values())

    def claim(self, name, ident):
        self.used.add(ident)
        self.map[name] = ident

    def resolve(self, wanted):
        """Give each account in `wanted` (name -> current id or None) an id.

        Ids the accounts already have are claimed before any new one is
        handed out, so a new account cannot take an existing one's id.
        """
        result = {}
        for name in sorted(wanted):
            for candidate in (wanted[name], self.map.get(name)):
                if candidate is not None and candidate not in self.used:
                    self.claim(name, candidate)
                    result[name] = candidate
                    break
        for name in sorted(wanted):
            if name in result:
                continue
            free = (
                i
                for i in range(ID_MIN, ID_MAX + 1)
                if i not in self.used and i not in self.retired
            )
            ident = next(free, None)
            if ident is None:
                sys.exit(f"users: out of free {self.kind}s for {name}")
            log(f"allocated {self.kind} {ident} for {name}")
            self.claim(name, ident)
            result[name] = ident
        return result


def to_int(s):
    try:
        return int(s)
    except (TypeError, ValueError):
        return None


def main():
    with open(sys.argv[1]) as f:
        spec = json.load(f)
    mutable = spec["mutableUsers"]

    passwd_cur = parse("/etc/passwd", 7)
    group_cur = parse("/etc/group", 4)
    shadow_cur = parse("/etc/shadow", 9) or {}

    uid_map = read_json(f"{STATE_DIR}/uid-map") or {}
    gid_map = read_json(f"{STATE_DIR}/gid-map") or {}
    prev_users = read_json(f"{STATE_DIR}/declarative-users")
    prev_groups = read_json(f"{STATE_DIR}/declarative-groups")

    # Before this script existed /etc/passwd and /etc/group were copied
    # wholesale from the generation, so on the first run everything in
    # them was declarative (nothing imperative survived an activation).
    if prev_users is None:
        prev_users = list(passwd_cur or {})
    if prev_groups is None:
        prev_groups = {
            name: [m for m in fields[3].split(",") if m]
            for name, fields in (group_cur or {}).items()
        }
    passwd_cur = passwd_cur or {}
    group_cur = group_cur or {}

    users = spec["users"]
    groups = spec["groups"]
    declared_users = {u["name"] for u in users}
    declared_groups = {g["name"] for g in groups}

    # Imperative accounts: kept only with mutableUsers, and only if no
    # earlier generation declared them (those were removed from the config)
    def imperative(cur, declared, prev):
        if not mutable:
            return []
        return [n for n in cur if n not in declared and n not in prev]

    kept_users = imperative(passwd_cur, declared_users, prev_users)
    kept_groups = imperative(group_cur, declared_groups, prev_groups)

    # ---- groups ----
    gids = Allocator("gid", gid_map)
    for g in groups:
        if g["gid"] is not None:
            gids.claim(g["name"], g["gid"])
    for name in kept_groups:
        gid = to_int(group_cur[name][2])
        if gid is not None:
            gids.claim(name, gid)

    gid_of = {}
    for g in groups:
        if g["gid"] is not None:
            gid_of[g["name"]] = g["gid"]
    gid_of.update(
        gids.resolve(
            {
                g["name"]: to_int(group_cur[g["name"]][2]) if g["name"] in group_cur else None
                for g in groups
                if g["gid"] is None
            }
        )
    )
    for name in kept_groups:
        gid_of[name] = to_int(group_cur[name][2])

    removed_users = {n for n in passwd_cur if n not in declared_users and n not in kept_users}
    group_lines = []
    for g in groups:
        members = list(dict.fromkeys(g["members"]))
        if mutable and g["name"] in group_cur:
            # Keep members added imperatively (gpasswd -a, usermod -aG),
            # but not ones a previous generation declared
            previously_declared = set(prev_groups.get(g["name"], []))
            for m in group_cur[g["name"]][3].split(","):
                if m and m not in members and m not in previously_declared and m not in removed_users:
                    members.append(m)
        group_lines.append(f"{g['name']}:x:{gid_of[g['name']]}:{','.join(members)}")
    for name in kept_groups:
        group_lines.append(":".join(group_cur[name]))

    # ---- users ----
    uids = Allocator("uid", uid_map)
    for u in users:
        if u["uid"] is not None:
            uids.claim(u["name"], u["uid"])
    for name in kept_users:
        uid = to_int(passwd_cur[name][2])
        if uid is not None:
            uids.claim(name, uid)

    uid_of = {u["name"]: u["uid"] for u in users if u["uid"] is not None}
    uid_of.update(
        uids.resolve(
            {
                u["name"]: to_int(passwd_cur[u["name"]][2]) if u["name"] in passwd_cur else None
                for u in users
                if u["uid"] is None
            }
        )
    )

    passwd_lines = []
    shadow_lines = []
    homes = []
    for u in users:
        name = u["name"]
        uid = uid_of[name]
        gid = gid_of.get(u["group"], 100)
        passwd_lines.append(
            f"{name}:x:{uid}:{gid}:{u['description']}:{u['home']}:{u['shell']}"
        )

        existing = shadow_cur.get(name)
        if u["hashedPassword"] is not None:
            if existing:
                fields = list(existing)
                fields[1] = u["hashedPassword"]
                shadow_lines.append(":".join(fields))
            else:
                shadow_lines.append(f"{name}:{u['hashedPassword']}:1::::::")
        elif existing:
            # Keep whatever is there: a hash set with passwd(1), or the
            # initialPassword hashed when the account was created
            shadow_lines.append(":".join(existing))
        elif u["initialPassword"] is not None:
            shadow_lines.append(f"{name}:{hash_password(u['initialPassword'])}:1::::::")
        else:
            shadow_lines.append(f"{name}:!:1::::::")

        if u["createHome"]:
            homes.append((u["home"], uid, gid))

    for name in kept_users:
        passwd_lines.append(":".join(passwd_cur[name]))
        if name in shadow_cur:
            shadow_lines.append(":".join(shadow_cur[name]))
        else:
            shadow_lines.append(f"{name}:!:1::::::")

    for name in sorted(removed_users):
        log(f"removing user {name} (uid {passwd_cur[name][2]})")

    # Allocation state first: if writing the account files fails, the ids
    # handed out are still recorded and will not be given to anyone else
    write_json(f"{STATE_DIR}/uid-map", uid_map)
    write_json(f"{STATE_DIR}/gid-map", gid_map)
    write_json(f"{STATE_DIR}/declarative-users", sorted(declared_users))
    write_json(
        f"{STATE_DIR}/declarative-groups",
        {g["name"]: sorted(set(g["members"])) for g in groups},
    )

    write_file("/etc/group", "\n".join(group_lines) + "\n", 0o644)
    write_file("/etc/passwd", "\n".join(passwd_lines) + "\n", 0o644)
    write_file("/etc/shadow", "\n".join(shadow_lines) + "\n", 0o600)

    # Home directories, owned by the ids just resolved. The top level is
    # chowned on every run (as NixOS does), which also repairs homes left
    # owned by another id.
    for home, uid, gid in homes:
        target = path(home)
        if not os.path.isdir(target):
            os.makedirs(target, exist_ok=True)
            os.chmod(target, 0o700)
            log(f"created home {home}")
        # Not root only when run against a scratch root (tests)
        if os.geteuid() == 0:
            os.chown(target, uid, gid)


if __name__ == "__main__":
    main()
