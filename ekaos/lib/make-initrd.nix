# Initramfs (initrd) builder for ekaos
# Creates a minimal initial ramdisk for stage-1 boot

{
  pkgs,
  lib,
  kernelPackages,
  availableKernelModules ? [ ],
  kernelModules ? [ ],
  compressor ? "gzip",
  extraUtilsCommands ? "",
  preLVMCommands ? "",
  postDeviceCommands ? "",
  postMountCommands ? "",
  luks ? {
    devices = { };
  },
  supportedFilesystems ? [
    "ext4"
    "vfat"
  ],
  # Filesystems to mount in stage 1 (entries of config.fileSystems), sorted
  # so that parents come first. The entry for "/" provides the default root
  # device; a root= kernel parameter overrides it.
  fileSystems ? [ ],
}:

let
  inherit (lib)
    concatStringsSep
    escapeShellArg
    filter
    findFirst
    hasPrefix
    optionalString
    ;

  # fstab-only options that mount(8)/the kernel do not understand
  isMountOption =
    opt:
    !(lib.elem opt [
      "auto"
      "noauto"
      "nofail"
      "user"
      "users"
      "nouser"
      "_netdev"
    ])
    && !(hasPrefix "x-" opt)
    && !(hasPrefix "comment=" opt);

  mountOptions =
    fs:
    let
      opts = filter isMountOption fs.options;
    in
    if opts == [ ] then "defaults" else concatStringsSep "," opts;

  fsDevice = fs: if fs.label != null then "/dev/disk/by-label/${fs.label}" else fs.device;

  # How stage 1 should treat the device of a filesystem:
  #   block   - resolve to a block device (UUID=, LABEL=, /dev/disk/by-*, /dev/...)
  #   bind    - bind mount of a path inside the new root
  #   special - pass the device string to mount as-is (tmpfs, overlay, ...)
  fsKind =
    fs:
    let
      dev = fsDevice fs;
    in
    if lib.elem "bind" fs.options then
      "bind"
    else if
      dev != null
      && (
        hasPrefix "/dev/" dev
        || lib.any (t: hasPrefix "${t}=" dev) [
          "UUID"
          "LABEL"
          "PARTUUID"
          "PARTLABEL"
        ]
      )
    then
      "block"
    else
      "special";

  rootFs = findFirst (fs: fs.mountPoint == "/") null fileSystems;
  extraFileSystems = filter (fs: fs.mountPoint != "/") fileSystems;

  # Compression commands
  compressorExe =
    {
      gzip = "${pkgs.gzip}/bin/gzip";
      bzip2 = "${pkgs.bzip2}/bin/bzip2";
      xz = "${pkgs.xz}/bin/xz";
      zstd = "${pkgs.zstd}/bin/zstd";
      lz4 = "${pkgs.lz4}/bin/lz4";
      lzop = "${pkgs.lzop}/bin/lzop";
    }
    .${compressor} or "${pkgs.gzip}/bin/gzip";

  # All kernel modules to include
  allModules = availableKernelModules ++ kernelModules;

  # Build minimal utilities for initramfs
  extraUtils =
    pkgs.runCommand "initrd-utils"
      {
        nativeBuildInputs = [
          pkgs.buildPackages.nukeReferences
          pkgs.buildPackages.patchelf
        ];
        allowedReferences = [ "out" ];
      }
      ''
        set +o pipefail

        mkdir -p $out/bin $out/lib

        # Copy statically-linked busybox (no dynamic linker needed in initrd)
        cp ${pkgs.pkgsStatic.busybox}/bin/busybox $out/bin/
        chmod u+w $out/bin/busybox

        # Create busybox symlinks for all needed applets
        for cmd in sh ash mkdir mknod switch_root cat cp mv rm ln chmod chown \
                   sleep echo test true false kill pidof ps grep sed awk cut sort uniq wc \
                   find xargs basename dirname readlink realpath pwd which env \
                   mount umount modprobe insmod lsmod rmmod head reboot; do
          ln -sf busybox $out/bin/$cmd
        done

        # Helper to copy a dynamically-linked binary and all its libraries
        copy_bin_and_libs() {
          local BIN="$1"
          cp "$BIN" $out/bin/
          chmod u+w "$out/bin/$(basename "$BIN")"

          # Copy the dynamic linker
          local INTERP=$(patchelf --print-interpreter "$BIN" 2>/dev/null) || INTERP=""
          if [ -n "$INTERP" ] && [ -f "$INTERP" ]; then
            cp -n "$INTERP" $out/lib/
            chmod u+w "$out/lib/$(basename "$INTERP")"
          fi

          # Copy shared libraries by resolving via ldd
          local LIBS=$(ldd "$BIN" 2>/dev/null | grep -o '/nix/store/[^ ]*') || LIBS=""
          for lib in $LIBS; do
            if [ -f "$lib" ]; then
              cp -n "$lib" $out/lib/
              chmod u+w "$out/lib/$(basename "$lib")"
            fi
          done
        }

        # Copy blkid for UUID-based root device lookup (no udev needed)
        copy_bin_and_libs ${pkgs.util-linux}/bin/blkid

        # Copy filesystem check tools (these need glibc, can't use busybox)
        ${optionalString (lib.elem "ext4" supportedFilesystems) ''
          copy_bin_and_libs ${pkgs.e2fsprogs}/bin/e2fsck
          ln -sf e2fsck $out/bin/fsck.ext4
        ''}

        ${optionalString (lib.elem "vfat" supportedFilesystems) ''
          copy_bin_and_libs ${pkgs.dosfstools}/bin/fsck.vfat
        ''}

        # Copy LUKS utilities if needed
        ${optionalString (luks.devices != { }) ''
          copy_bin_and_libs ${pkgs.cryptsetup}/bin/cryptsetup
        ''}

        # Extra utilities from configuration
        ${extraUtilsCommands}

        # Fix up dynamically-linked binaries to be self-contained:
        # set interpreter and RPATH to $out/lib, strip, nuke external refs,
        # then re-patch (nuke-refs destroys store hashes in the binary)
        patch_dynamic_bins() {
          local ldso=$(find $out/lib -name 'ld-linux-*.so.*' -o -name 'ld-*.so.*' 2>/dev/null | head -1)
          for bin in $out/bin/*; do
            [ -f "$bin" ] && [ ! -L "$bin" ] || continue
            # strip debug symbols (may fail on static binaries — that's fine)
            strip -s "$bin" 2>/dev/null || :
            # only patch ELF binaries that have a dynamic interpreter
            patchelf --print-interpreter "$bin" >/dev/null 2>&1 || continue
            if [ -n "$ldso" ]; then
              patchelf --set-interpreter "$ldso" --set-rpath $out/lib "$bin"
            fi
          done
        }

        patch_dynamic_bins
        find $out/lib -type f -exec strip -s {} \; 2>/dev/null || :

        # Nuke references to other store paths (self-references via $out are OK)
        nuke-refs $out/bin/* $out/lib/*

        # Re-patch after nuke-refs (which destroys store hashes)
        patch_dynamic_bins
      '';

  # Stage-1 init script
  bootStage1 = pkgs.writeScript "init" bootStage1Text;
  bootStage1Text = ''
    #!/bin/sh

    fail() {
      echo "FATAL: $1"
      echo "Dropping to emergency shell"
      exec /bin/sh
    }

    # Set up basic environment
    export PATH=/bin
    export LD_LIBRARY_PATH=/lib

    # Mount essential filesystems
    mount -t proc proc /proc
    mount -t sysfs sysfs /sys
    mount -t devtmpfs devtmpfs /dev
    mount -t tmpfs tmpfs /run

    # Redirect output to serial console if available
    if [ -e /dev/ttyS0 ]; then
      exec > /dev/ttyS0 2>&1 < /dev/ttyS0
    fi

    echo "ekaos stage-1 init starting..."

    # Create device nodes
    mkdir -p /dev/pts /dev/shm
    mount -t devpts devpts /dev/pts
    mount -t tmpfs tmpfs /dev/shm

    echo "Loading kernel modules..."
    # Set up /sbin/modprobe so the kernel's request_module() can auto-load dependencies
    mkdir -p /sbin
    ln -sf /bin/modprobe /sbin/modprobe
    # /lib/modules is a symlink to the module closure — modprobe finds them at /lib/modules/VERSION/
    ${concatStringsSep "\n" (
      map (mod: ''
        modprobe ${mod} 2>/dev/null || echo "  ${mod}: not available"
      '') allModules
    )}

    # Wait for devices to settle
    sleep 1

    ${preLVMCommands}

    # Unlock LUKS devices
    ${concatStringsSep "\n" (
      lib.mapAttrsToList (name: dev: ''
        echo "Unlocking LUKS device ${dev.device}..."
        ${
          if dev.keyFile != null then
            "cryptsetup luksOpen ${dev.device} ${
              if dev.name != "" then dev.name else name
            } --key-file=${dev.keyFile} ${optionalString dev.allowDiscards "--allow-discards"}"
          else
            "cryptsetup luksOpen ${dev.device} ${
              if dev.name != "" then dev.name else name
            } ${optionalString dev.allowDiscards "--allow-discards"}"
        }
      '') luks.devices
    )}

    ${postDeviceCommands}

    # Resolve a device specification (UUID=, LABEL=, PARTUUID=, PARTLABEL=,
    # /dev/disk/by-{uuid,label,partuuid,partlabel}/..., or a /dev path) to a
    # block device. There is no udev in stage 1, so /dev/disk/by-* links do
    # not exist; scan /proc/partitions with blkid instead.
    resolveDevice() {
      local spec="$1" tag="" val="" name dev v
      case "$spec" in
        UUID=*) tag=UUID; val="''${spec#UUID=}" ;;
        LABEL=*) tag=LABEL; val="''${spec#LABEL=}" ;;
        PARTUUID=*) tag=PARTUUID; val="''${spec#PARTUUID=}" ;;
        PARTLABEL=*) tag=PARTLABEL; val="''${spec#PARTLABEL=}" ;;
        /dev/disk/by-uuid/*) tag=UUID; val="''${spec#/dev/disk/by-uuid/}" ;;
        /dev/disk/by-label/*) tag=LABEL; val="''${spec#/dev/disk/by-label/}" ;;
        /dev/disk/by-partuuid/*) tag=PARTUUID; val="''${spec#/dev/disk/by-partuuid/}" ;;
        /dev/disk/by-partlabel/*) tag=PARTLABEL; val="''${spec#/dev/disk/by-partlabel/}" ;;
      esac
      if [ -b "$spec" ]; then
        echo "$spec"
        return 0
      fi
      [ -n "$tag" ] || return 1
      case "$tag" in
        *UUID) val=$(echo "$val" | awk '{ print tolower($0) }') ;;
      esac
      for name in $(awk 'NR > 2 { print $4 }' /proc/partitions); do
        dev="/dev/$name"
        [ -b "$dev" ] || continue
        v=$(blkid -c /dev/null -s "$tag" -o value "$dev" 2>/dev/null) || continue
        case "$tag" in
          *UUID) v=$(echo "$v" | awk '{ print tolower($0) }') ;;
        esac
        if [ -n "$v" ] && [ "$v" = "$val" ]; then
          echo "$dev"
          return 0
        fi
      done
      return 1
    }

    # Wait up to ~20 seconds for a device to appear, print its path
    waitDevice() {
      local spec="$1" dev
      for _ in $(busybox seq 1 40); do
        if dev=$(resolveDevice "$spec"); then
          echo "$dev"
          return 0
        fi
        echo "Waiting for $spec..." >&2
        sleep 0.5
      done
      return 1
    }

    # Run fsck on a block device if a checker for its type is in the initrd.
    # Exit codes (fsck(8)): 0 clean, 1 errors corrected, 2 corrected and a
    # reboot is required, >= 4 errors left uncorrected.
    checkFS() {
      local dev="$1" type="$2" opts="$3" rc
      [ "$FSCK_SKIP" = 1 ] && return 0
      case ",$opts," in
        *,ro,*) return 0 ;;
      esac
      if [ -z "$type" ] || [ "$type" = auto ]; then
        type=$(blkid -c /dev/null -s TYPE -o value "$dev" 2>/dev/null)
      fi
      [ -n "$type" ] && [ -x "/bin/fsck.$type" ] || return 0
      echo "Checking $dev ($type)..."
      "/bin/fsck.$type" -a "$dev"
      rc=$?
      if [ $((rc & 2)) -ne 0 ]; then
        echo "fsck on $dev requires a reboot, rebooting..."
        sleep 3
        reboot -f
      fi
      if [ "$rc" -ge 4 ]; then
        fail "fsck on $dev failed with exit code $rc"
      fi
      return 0
    }

    # mountFS SPEC TARGET FSTYPE OPTIONS KIND CHECK
    mountFS() {
      local spec="$1" target="$2" type="$3" opts="$4" kind="$5" check="$6" dev
      case "$kind" in
        block)
          if ! dev=$(waitDevice "$spec"); then
            echo "Device $spec for $target did not appear"
            echo "Available block devices:"
            blkid -c /dev/null 2>/dev/null || cat /proc/partitions
            fail "cannot mount $target"
          fi
          if [ "$check" = 1 ]; then
            checkFS "$dev" "$type" "$opts"
          fi
          ;;
        bind) dev="/mnt-root$spec" ;;
        *) dev="$spec" ;;
      esac
      echo "Mounting $dev on $target..."
      mkdir -p "$target"
      if [ -z "$type" ] || [ "$type" = auto ]; then
        mount -o "$opts" "$dev" "$target" || fail "failed to mount $dev on $target"
      else
        mount -t "$type" -o "$opts" "$dev" "$target" || fail "failed to mount $dev on $target"
      fi
    }

    # Find and mount root filesystem
    mkdir -p /mnt-root

    # Defaults from fileSystems."/"; root=, rootfstype= and rootflags= on the
    # kernel command line override them.
    ROOT_SPEC=${escapeShellArg (if rootFs != null then fsDevice rootFs else "")}
    ROOT_FSTYPE=${escapeShellArg (if rootFs != null then rootFs.fsType else "auto")}
    ROOT_OPTIONS=${escapeShellArg (if rootFs != null then mountOptions rootFs else "defaults")}
    ROOT_CHECK=${if rootFs != null && rootFs.noCheck then "0" else "1"}
    ROOT_SKIP=""
    FSCK_SKIP=""
    for param in $(cat /proc/cmdline); do
      case "$param" in
        root=live:*)
          # Live media: the root is assembled by postDeviceCommands
          ROOT_SKIP=1
          ;;
        root=*)
          ROOT_SPEC="''${param#root=}"
          ;;
        rootfstype=*)
          ROOT_FSTYPE="''${param#rootfstype=}"
          ;;
        rootflags=*)
          ROOT_OPTIONS="''${param#rootflags=}"
          ;;
        fsck.mode=skip)
          FSCK_SKIP=1
          ;;
      esac
    done

    # Skip if postDeviceCommands already set up /mnt-root (e.g. live media)
    if grep -q " /mnt-root " /proc/mounts; then
      ROOT_SKIP=1
    fi

    if [ -z "$ROOT_SKIP" ]; then
      if [ -z "$ROOT_SPEC" ]; then
        if [ -e /dev/mapper/cryptroot ]; then
          ROOT_SPEC="/dev/mapper/cryptroot"
        else
          echo "No root filesystem configured (fileSystems.\"/\" or root=), trying /dev/vda2"
          ROOT_SPEC="/dev/vda2"
        fi
      fi

      echo "Mounting root filesystem $ROOT_SPEC..."
      mountFS "$ROOT_SPEC" /mnt-root "$ROOT_FSTYPE" "$ROOT_OPTIONS" block "$ROOT_CHECK"

      # Filesystems needed for boot (neededForBoot, /nix, /nix/store)
      ${concatStringsSep "\n  " (
        map (
          fs:
          "mountFS ${
            concatStringsSep " " (
              map escapeShellArg [
                (if fsDevice fs != null then fsDevice fs else fs.fsType)
                "/mnt-root${fs.mountPoint}"
                fs.fsType
                (mountOptions fs)
                (fsKind fs)
                (if fs.noCheck then "0" else "1")
              ]
            )
          }"
        ) extraFileSystems
      )}
    fi

    ${postMountCommands}

    echo "Switching to real root..."
    # Create mount points on root filesystem if they don't exist
    mkdir -p /mnt-root/proc /mnt-root/sys /mnt-root/dev /mnt-root/run /mnt-root/tmp

    # Move mounts to new root
    mount --move /proc /mnt-root/proc
    mount --move /sys /mnt-root/sys
    mount --move /dev /mnt-root/dev
    mount --move /run /mnt-root/run

    # Parse init= from kernel command line to find the real init
    REAL_INIT="/init"
    for param in $(cat /mnt-root/proc/cmdline); do
      case "$param" in
        init=*)
          REAL_INIT="''${param#init=}"
          ;;
      esac
    done

    echo "Executing $REAL_INIT..."
    exec switch_root /mnt-root "$REAL_INIT" || fail "switch_root failed"
  '';

  # Build a minimal closure of only the needed kernel modules
  modulesTree = kernelPackages.kernel.makeModulesClosure {
    rootModules = allModules;
    kernel = kernelPackages.kernel.modules;
    firmware = [ ];
    allowMissing = true;
  };

  # Decompressed kernel modules tree for busybox modprobe (which lacks xz support).
  # Output: $out/modules/VERSION/{kernel/..., modules.dep, ...}
  decompressedModules =
    pkgs.runCommand "initrd-modules"
      {
        nativeBuildInputs = [
          pkgs.buildPackages.xz
          pkgs.buildPackages.kmod
        ];
      }
      ''
        mkdir -p $out/modules
        cp -r ${modulesTree}/lib/modules/* $out/modules/
        chmod -R u+w $out/modules
        find $out/modules -name '*.ko.xz' -exec xz -d {} \;
        find $out/modules -name '*.ko.zst' -exec zstd -d --rm {} \;
        # Regenerate modules.dep for the decompressed .ko files
        # depmod -b BASE looks for BASE/lib/modules/VERSION
        mkdir -p $out/lib
        ln -sf $out/modules $out/lib/modules
        kernelVersion=$(ls $out/modules)
        depmod -b $out -a "$kernelVersion"
        rm $out/lib/modules
        rmdir $out/lib
      '';

  # Combined /lib directory with both shared libraries and kernel modules
  # This allows modprobe to find modules at the standard /lib/modules/VERSION/ path
  combinedLib = pkgs.runCommand "initrd-lib" { } ''
    mkdir -p $out
    # Symlink shared libraries from extraUtils
    for f in ${extraUtils}/lib/*; do
      ln -sf "$f" $out/
    done
    # Symlink decompressed kernel modules
    ln -sf ${decompressedModules}/modules $out/modules
  '';

in

lib.extendDerivation true { inherit bootStage1 bootStage1Text; } (
  pkgs.linux.makeInitrd {
    contents = [
      {
        object = bootStage1;
        symlink = "/init";
      }
      {
        object = "${extraUtils}/bin";
        symlink = "/bin";
      }
      {
        object = combinedLib;
        symlink = "/lib";
      }
    ];

    compressor = compressorExe;
  }
)
