# Give GCC a fixed -frandom-seed so its otherwise random names (LTO sections,
# some internal symbols) are deterministic.
#
# mkDerivation sets NIX_RANDOM_SEED from a hash of the package's name without
# its version, so the seed, and with it every compile's arguments, stays the
# same across rebuilds, version bumps and dependency changes. That lets a
# compile cache such as ekacache reuse unchanged objects. Packages without a
# name fall back to the last part of the out path. NIX_OUTPATH_USED_AS_RANDOM_SEED
# still wins when set. The value is cut to 10 characters so an out path's hash
# cannot cause reference cycles.
NIX_CFLAGS_COMPILE="${NIX_CFLAGS_COMPILE:-} -frandom-seed=$(
    randSeed=${NIX_OUTPATH_USED_AS_RANDOM_SEED:-${NIX_RANDOM_SEED:-$out}}
    outbase="${randSeed##*/}"
    randomseed="${outbase:0:10}"
    echo $randomseed
)"
export NIX_CFLAGS_COMPILE
