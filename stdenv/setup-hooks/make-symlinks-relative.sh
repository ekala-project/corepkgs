# symlinks are often created in postFixup
# don't use fixupOutputHooks, it is before postFixup
postFixupHooks+=(_makeSymlinksRelativeInAllOutputs)

# For every symlink in $output that refers to another file in $output
# ensure that the symlink is relative. This removes references to the output
# has from the resulting store paths and thus the NAR files.
#
# find selects the symlinks by their target (-lname), so the ones that don't
# point into $prefix cost nothing, and prints the target itself (%l) for ln.
# No process is started per symlink except ln, and those run in parallel:
# an output can have thousands of symlinks.
_makeSymlinksRelative() {
    if [ "${dontRewriteSymlinks-}" ] || [ ! -e "$prefix" ]; then
       return
    fi

    local -a intoPrefix=('(' -lname "$prefix" -o -lname "$prefix/*" ')')

    find "$prefix" -type l "${intoPrefix[@]}" \
        -printf "rewriting symlink %p to be relative to $prefix\n"
    find "$prefix" -xtype l "${intoPrefix[@]}" \
        -printf "the symlink %p is broken, it points to %l (which is missing)\n"
    find "$prefix" -type l "${intoPrefix[@]}" -printf '%l\0%p\0' \
        | xargs -0 -r -n2 -P "$NIX_BUILD_CORES" ln -snrf
}

_makeSymlinksRelativeInAllOutputs() {
  local output
  for output in $(getAllOutputNames); do
    prefix="${!output}" _makeSymlinksRelative
  done
}
