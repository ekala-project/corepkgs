# Enumerates every package in the repository: each top-level attribute, plus
# every variant of each `pkgs-many` package, plus every derivation reachable
# through attribute sets marked with `recurseIntoAttrs` (i.e. those that set
# `recurseForDerivations = true`), plus the specialty linux kernels
# (`linux.zen`, `linux.hardened`, ...) and the default kernel's module set
# (`linux.pkgs`).
#
# `targets` also includes every package in each variant's own package set
# (`lua.v5_1.pkgs`, `python3.v3_12.pkgs`, ...) and in each specialty kernel's
# module set (`linux.zen.pkgs`, ...); `buildable` does not.
#
# Variants live one level down (`cmake.v4`), so enumerating attribute names
# alone reaches only the default one. Their names come from the `variants`
# passthru rather than `pkgs-many/*/variants.nix`, so CI checks the same public
# package interface that users consume.
#
# Aliases are disabled. They are shims for a package already covered under its
# canonical name, so evaluating them only repeats work.
#
# When `checkMeta` is enabled, `handleEvalIssue` decides which rejections are bugs.
# `unknown-meta` and `broken-outputs` mean the `meta` itself is malformed, so
# they `abort` and name the package. Everything else -- broken, blocklisted,
# unsupported, insecure -- is a package correctly refusing to evaluate here,
# and `throw`s.
#
# What is left cannot be caught by `tryEval` and so fails the job with Nix's
# own message and source location: a missing `callPackage` argument, a missing
# attribute, or a type error. Those are the real bugs.
#
# Usage:
#   nix-instantiate --eval --strict ci/eval.nix
#   nix build --file ci/packages.nix buildable

{
  checkMeta ? false,
  # iets evaluates in pure mode, where `builtins.currentSystem` does not
  # exist, so the system has to be passed explicitly.
  system ? "x86_64-linux",
}:

let
  lib = import ../lib.nix { };

  pkgs = import ../. {
    inherit system;
    config = {
      aliases.nixpkgs = false;
      inherit checkMeta;

      # Prevent non-redistributable packages from entering the binary cache.
      # Redistributable unfree packages (drivers, firmware) are fine.
      blocklistedLicenses = lib.filter (
        license: lib.isAttrs license && !(license.redistributable or true)
      ) (lib.attrValues lib.licenses);

      handleEvalIssue =
        reason: msg:
        if
          builtins.elem reason [
            "unknown-meta"
            "broken-outputs"
          ]
        then
          abort msg
        else
          throw msg;
    };
  };

  # Forcing `drvPath` resolves every dependency and, for ci/eval.nix, runs
  # `check-meta`. `package` arrives unforced, so a lookup that throws is caught
  # here too.
  probe =
    package:
    let
      value = builtins.tryEval package;
    in
    builtins.tryEval (
      if value.success && lib.isDerivation value.value then
        builtins.seq value.value.drvPath null
      else
        null
    );

  # Every package under `pkgs-many` must preserve the public `variants`
  # passthru, including packages replaced in `top-level.nix`.
  variantsOf =
    name:
    let
      variants = builtins.tryEval pkgs.${name}.variants;
    in
    if variants.success then
      variants.value
    else
      abort "${name}: pkgs-many package does not expose .variants";

  # Check whether a value is a derivation whose drvPath can be forced.
  isBuildable =
    value:
    let
      result = builtins.tryEval (lib.isDerivation value && builtins.seq value.drvPath true);
    in
    result.success && result.value;

  # texlive scheme environments (texliveBasic … texliveFull …) are buildEnv
  # wrappers that pull in thousands of TeX packages.  Forcing drvPath on
  # them re-evaluates every inner derivation (check-meta, dependency
  # validation, etc.) even though those packages are already covered
  # individually through `texlivePackages`.  texliveFull alone accounts for
  # ~50 % of total eval time, so skip all scheme envs here.
  texliveSchemes = [
    "texliveBasic"
    "texliveBookPub"
    "texliveConTeXt"
    "texliveFull"
    "texliveGUST"
    "texliveInfraOnly"
    "texliveMedium"
    "texliveMinimal"
    "texliveSmall"
    "texliveTeTeX"
  ];

  # Recursively collect named pairs from an attrset whose
  # `recurseForDerivations` is true, using a dotted prefix for names.
  collectRecursive =
    prefix: attrs:
    lib.concatMap (
      name:
      let
        fullName = "${prefix}.${name}";
        raw = builtins.tryEval attrs.${name};
      in
      if !raw.success then
        [ ]
      else if lib.isDerivation raw.value then
        [
          {
            name = fullName;
            value = raw.value;
          }
        ]
      else if
        builtins.isAttrs raw.value
        && (builtins.tryEval (raw.value.recurseForDerivations or false)).value or false
      then
        collectRecursive fullName raw.value
      else
        [ ]
    ) (builtins.attrNames attrs);

  names = builtins.filter (n: !builtins.elem n texliveSchemes) (builtins.attrNames pkgs);
  manyVariantNames = builtins.attrNames (builtins.readDir ../pkgs-many);

  # Build named pairs { name; value; } for top-level attrs and variants.
  # When an attribute is not a derivation but has `recurseForDerivations = true`
  # (set by `lib.recurseIntoAttrs`), recurse into it to collect the derivations
  # it contains.
  topLevel = lib.concatMap (
    name:
    let
      raw = builtins.tryEval pkgs.${name};
    in
    if !raw.success then
      [ ]
    else if lib.isDerivation raw.value then
      [
        {
          inherit name;
          value = raw.value;
        }
      ]
    else if
      builtins.isAttrs raw.value
      && (builtins.tryEval (raw.value.recurseForDerivations or false)).value or false
    then
      collectRecursive name raw.value
    else
      [
        {
          inherit name;
          value = raw.value;
        }
      ]
  ) names;

  variantPairs = lib.concatMap (
    name:
    let
      variants = variantsOf name;
    in
    map (vname: {
      name = "${name}.${vname}";
      value = variants.${vname};
    }) (builtins.attrNames variants)
  ) manyVariantNames;

  # Packages in variant package sets that are known to fail evaluation, keyed
  # by `<package>` (every variant) or `<package>.<variant>`. The `linux` entries
  # also apply to `linux.pkgs` and to every specialty kernel's module set. Each
  # entry is a real bug: drop it in the PR that fixes it.
  brokenVariantPackages = {
    linux = [
      # Missing dependencies, not packaged in corepkgs.
      "ajantv2" # libajantv2
      "ax99100" # dos2unix
      "bcachefs" # bcachefs-tools
      "dpdk" # dpdk
      "mstflint_access" # mstflint
      "oci-seccomp-bpf-hook" # oci-seccomp-bpf-hook
      "sheep-net" # basiliskii
      "sysdig" # luajit
      # pkgs/linux-support/pkgs/zfs/generic.nix takes `linuxPackages`, which
      # the kernel package set does not provide.
      "zfs_2_3"
      "zfs_2_4"
      "zfs_unstable"
    ];
  };

  # Collect the package set `package` carries as `package.pkgs`, if any, minus
  # the packages in `broken`. `package` arrives unforced, so a lookup that
  # throws is caught here too.
  packageSetPairs =
    prefix: package: broken:
    let
      set = builtins.tryEval (package.pkgs or null);
    in
    if set.success && builtins.isAttrs set.value then
      collectRecursive "${prefix}.pkgs" (builtins.removeAttrs set.value broken)
    else
      [ ];

  # Many variants carry their own package set (`python3.v3_12.pkgs`,
  # `lua.v5_1.pkgs`, `perl.v5_40.pkgs`, ...). Only the default variant's set is
  # reachable from the top level, and not as a set marked `recurseIntoAttrs`, so
  # without this a package that is broken against any interpreter would slip
  # through.
  variantSetPairs = lib.concatMap (
    name:
    let
      variants = variantsOf name;
    in
    lib.concatMap (
      vname:
      packageSetPairs "${name}.${vname}" variants.${vname} (
        brokenVariantPackages.${name} or [ ] ++ brokenVariantPackages."${name}.${vname}" or [ ]
      )
    ) (builtins.attrNames variants)
  ) manyVariantNames;

  # `linux` is itself a derivation, the default kernel, so `topLevel` stops
  # there and never reaches what it carries: the specialty kernels
  # (`linux.zen`, `linux.hardened`, `linux.rt_6_12`, `linux.rpi4`, ...) and the
  # module set built against the default kernel (`linux.pkgs`).
  #
  # Both are built, like the mainline kernels (`linux.v6_12`) and the package
  # sets exposed at the top level (`python313Packages`). Each specialty kernel
  # also carries its own module set, which is evaluated but not built, like the
  # variant package sets.
  brokenLinuxPackages = brokenVariantPackages.linux;
  linuxKernelPairs = collectRecursive "linux" pkgs.linux.specialtyKernels;
  linuxPkgsPairs = packageSetPairs "linux" pkgs.linux brokenLinuxPackages;
  linuxKernelSetPairs = lib.concatMap (
    pair: packageSetPairs pair.name pair.value brokenLinuxPackages
  ) linuxKernelPairs;

  allPairs = topLevel ++ variantPairs ++ linuxKernelPairs ++ linuxPkgsPairs;

  # Variant package sets are evaluated but not built: building every package
  # against every interpreter and kernel would multiply the CI build load.
  targets = map (pair: pair.value) (allPairs ++ variantSetPairs ++ linuxKernelSetPairs);
in
{
  inherit probe targets;

  # Attribute set of all buildable derivations, keyed by name.
  buildable = builtins.listToAttrs (builtins.filter (pair: isBuildable pair.value) allPairs);
}
