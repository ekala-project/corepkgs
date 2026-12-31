fixupOutputHooks+=('if [ -z "${dontGzipMan-}" ]; then compressManPages "$prefix"; fi')

compressManPages() {
    local dir="$1"

    if [ -L "$dir"/share ] || [ -L "$dir"/share/man ] || [ ! -d "$dir/share/man" ]
        then return
    fi
    echo "gzipping man pages under $dir/share/man/"

    # Compress all uncompressed manpages.  Don't follow symlinks, etc.
    # gzip -f is needed to not error out on hard links.
    find "$dir"/share/man/ -type f -a '!' -regex '.*\.\(bz2\|gz\|xz\)$' -print0 \
        | xargs -0 -r -n1 -P "$NIX_BUILD_CORES" gzip -n -f

    # Point symlinks to compressed manpages. Packages can have thousands of
    # them (openssl has 5658), so nothing here runs a process per link:
    # one realpath resolves them all, the test is a builtin, and the links
    # are made in parallel. They are made relative (ln -r), which leaves
    # _makeSymlinksRelative nothing to do for them.
    local -a links targets newLinks=() oldLinks=()
    local i
    mapfile -d '' links < <(find "$dir"/share/man/ -type l -a '!' -regex '.*\.\(bz2\|gz\|xz\)$' -print0)
    if [ "${#links[@]}" -eq 0 ]; then return; fi
    # -m prints one path per link, dangling or not, so the arrays line up.
    mapfile -d '' targets < <(printf '%s\0' "${links[@]}" | xargs -0 realpath -m -z --)
    for i in "${!links[@]}"; do
        if [ -f "${targets[i]}".gz ]; then
            newLinks+=("${targets[i]}".gz "${links[i]}".gz)
            oldLinks+=("${links[i]}")
        fi
    done
    if [ "${#oldLinks[@]}" -eq 0 ]; then return; fi
    printf '%s\0' "${newLinks[@]}" | xargs -0 -n2 -P "$NIX_BUILD_CORES" ln -sfr
    printf '%s\0' "${oldLinks[@]}" | xargs -0 rm -f
}
