# Keep the existing systemd and its consumers on their current ABI.
# This variant uses the v262 patch set from Nixpkgs c555305170f8.
{
  lib,
  stdenv,
  systemd,
  fetchFromGitHub,
  kexec-tools,
  targetPackages,
  python3Packages,
  pkgsCross,
  withUkify ? false,
}:
let
  base = systemd.override {
    pname = if withUkify then "systemd-ukify" else "systemd";
    withGcrypt = false;
    inherit withUkify;
  };
  inherit (base) util-linux;
in
base.overrideAttrs (
  finalAttrs: old: {
    version = "262.2";
    src = fetchFromGitHub {
      owner = "systemd";
      repo = "systemd";
      tag = "v${finalAttrs.version}";
      hash = "sha256-BNL7ah1mtw4G94Sbuj9RL7/XDliI3lZFi0XBeQcMtqg=";
    };

    patches = [
      ./0001-Don-t-try-to-unmount-nix-or-nix-store.patch
      ./0002-Change-usr-share-zoneinfo-to-etc-zoneinfo.patch
      ./0003-add-rootprefix-to-lookup-dir-paths.patch
      ./0004-path-util.h-add-placeholder-for-DEFAULT_PATH_NORMAL.patch
      ./0005-core-don-t-taint-on-unmerged-usr.patch
    ];

    postPatch = ''
      substituteInPlace src/basic/path-util.h \
        --replace-fail "@defaultPathNormal@" "${placeholder "out"}/bin/"
    ''
    + lib.optionalString old.mesonFeatures.bpf-framework ''
      substituteInPlace src/bpf/meson.build \
        --replace-fail "find_program('clang'" "find_program('${stdenv.cc.targetPrefix}clang'"
    ''
    + lib.optionalString withUkify ''
      substituteInPlace src/ukify/ukify.py \
        --replace-fail "'readelf'" "'${targetPackages.stdenv.cc.bintools.targetPrefix}readelf'" \
        --replace-fail "/usr/lib/systemd/boot/efi" "$out/lib/systemd/boot/efi"
    ''
    + ''
      shopt -s extglob
      patchShebangs tools test src/!(rpm|kernel-install|ukify) src/kernel-install/test-kernel-install.sh
    '';

    # ukify now uses Python cryptography for PE signing.
    buildInputs =
      if withUkify then
        lib.remove (python3Packages.python.withPackages (ps: [ ps.pefile ])) old.buildInputs
        ++ [
          (python3Packages.python.withPackages (ps: [
            ps.cryptography
            ps.pefile
          ]))
        ]
      else
        old.buildInputs;

    mesonFeatures =
      builtins.removeAttrs old.mesonFeatures [
        "libidn"
        "libiptc"
      ]
      // {
        imds = true;
      };
    mesonEntries =
      builtins.removeAttrs old.mesonEntries [
        "sysvinit-path"
        "sysvrcnd-path"
      ]
      // {
        time-epoch = "1793885120";
        swapon-path = "${lib.getOutput "swap" util-linux}/sbin/swapon";
        swapoff-path = "${lib.getOutput "swap" util-linux}/sbin/swapoff";
        ${if lib.meta.availableOn stdenv.hostPlatform kexec-tools then "kexec-path" else null} =
          "${kexec-tools}/bin/kexec";
        # Both require a kernel-specific vmlinux.h in addition to libbpf.
        nsresourced = false;
        mountfsd = false;
        sysinstall = true;
      };

    # The v262 build reads its external helper paths from Meson options.
    preConfigure = ''
      substituteInPlace src/libsystemd/sd-journal/catalog.c \
        --replace-fail /usr/lib/systemd/catalog/ $out/lib/systemd/catalog/
    '';

    postConfigure = ''
      substituteInPlace config.h \
        --replace-fail "SYSTEMD_BINARY_PATH" "_SYSTEMD_BINARY_PATH" \
        --replace-fail "SYSTEM_SHUTDOWN_PATH" "_SYSTEM_SHUTDOWN_PATH" \
        --replace-fail "SYSTEM_SLEEP_PATH" "_SYSTEM_SLEEP_PATH"
    '';

    env = old.env // {
      NIX_CFLAGS_COMPILE = toString [
        "-DSYSTEMD_BINARY_PATH=\"/run/current-system/systemd/lib/systemd/systemd\""
        "-DSYSTEM_SHUTDOWN_PATH=\"/etc/systemd/system-shutdown\""
        "-DSYSTEM_SLEEP_PATH=\"/etc/systemd/system-sleep\""
      ];
    };

    passthru = old.passthru // {
      withNsresourced = false;
      withMountfsd = false;
      tests = old.passthru.tests // {
        cross =
          (if stdenv.buildPlatform.isAarch64 then pkgsCross.gnu64 else pkgsCross.aarch64-multiplatform)
          .systemd_262;
      };
      ekapkgs-update.semver-strategy = "patch";
    };

    # The v262 musl port also needs libucontext.
    meta = old.meta // {
      badPlatforms = old.meta.badPlatforms ++ [ { libc = "musl"; } ];
    };
  }
)
