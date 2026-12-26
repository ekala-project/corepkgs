# shellcheck shell=bash
#
# goCgoCacheSafe: may this cgo build share Go's build cache through ecd?
#
# An ec whose gocacheprog keys native outputs on the C environment (ekacache
# Q-GO-9) covers the compiler, the NIX_* flags, PKG_CONFIG* and the compiler
# search paths. What neither Go's action ID nor ec covers is a C input that is
# not a store path and not a file in the cgo package's own directory: a header
# or library elsewhere in the source tree, which can change from one version of
# the package to the next while every key stays the same. This check refuses the
# cache when the build might read one. It is conservative: anything it cannot
# rule out counts as unsafe, which costs hits, never correctness.
#
# Run from the module root, after vendor/ is in place. Prints the reason and
# returns 1 when the cache must not be used.

_goCgoStore=${NIX_STORE:-/nix/store}

# a path a C compile or link may read: fine when it is in the store
_goCgoPathOk() {
    [[ $1 == "$_goCgoStore"/* ]]
}

# the paths compiler and linker options in "$1" read
_goCgoFlagsOk() {
    local -a words
    read -r -a words <<<"$1"
    local i w next opt
    for ((i = 0; i < ${#words[@]}; i++)); do
        w=${words[i]}
        for opt in -isystem -iquote -idirafter -imacros -include -I -L --sysroot; do
            if [[ $w == "$opt" ]]; then
                next=${words[i + 1]:-}
                ((i++))
                _goCgoPathOk "$next" || {
                    echo "$opt $next"
                    return 1
                }
                break
            elif [[ $w == "$opt"* ]]; then
                next=${w#"$opt"}
                _goCgoPathOk "${next#=}" || {
                    echo "$w"
                    return 1
                }
                break
            fi
        done
    done
}

goCgoCacheSafe() {
    local v bad
    # replaced modules outside the module root, and workspaces, are not scanned
    if [[ -e go.work ]]; then
        echo "go.work is not scanned"
        return 1
    fi
    if [[ -e go.mod ]] && grep -Eq '=>[[:space:]]*(\.\./|/)' go.mod; then
        echo "go.mod replaces a module with a directory outside the module"
        return 1
    fi

    # include and library paths from the environment
    for v in CGO_CFLAGS CGO_CPPFLAGS CGO_CXXFLAGS CGO_FFLAGS CGO_LDFLAGS \
        NIX_CFLAGS_COMPILE NIX_CFLAGS_COMPILE_BEFORE NIX_LDFLAGS NIX_LDFLAGS_BEFORE; do
        if ! bad=$(_goCgoFlagsOk "${!v:-}"); then
            echo "$v reads $bad"
            return 1
        fi
    done
    for v in CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH OBJC_INCLUDE_PATH LIBRARY_PATH; do
        local -a dirs
        IFS=: read -r -a dirs <<<"${!v:-}"
        local d
        for d in "${dirs[@]}"; do
            [[ -z $d ]] || _goCgoPathOk "$d" || {
                echo "$v has $d"
                return 1
            }
        done
    done

    # the main module's cgo packages, whatever their build tags; vendor/ and
    # the directories go ignores (testdata, _*, .*) are not packages of it
    local -a cgoDirs
    mapfile -t cgoDirs < <(
        find . \( -path ./vendor -o -name testdata -o -name '_*' -o -name '.?*' \) -prune \
            -o -type f -name '*.go' -print0 |
            xargs -0 -r grep -lE '^[[:space:]]*(import[[:space:]]+)?"C"[[:space:]]*$' |
            xargs -r -n1 dirname | sort -u
    )
    local dir f
    for dir in "${cgoDirs[@]}"; do
        # #cgo directives that add include or library paths, or name the tree
        if f=$(grep -lE '^[[:space:]]*(//)?[[:space:]]*#cgo[[:space:]].*(-I|-i(system|quote|dirafter|nclude|macros)|-L|--sysroot|\$\{SRCDIR\})' \
            "$dir"/*.go 2>/dev/null | head -1) && [[ -n $f ]]; then
            echo "$f: a #cgo directive adds a search path"
            return 1
        fi
        # includes that leave the package directory
        if f=$(grep -lE '^[[:space:]]*(//)?[[:space:]]*#[[:space:]]*(include|import|include_next)[[:space:]]*("[^"]*/|<[^>]*\.\.)' \
            "$dir"/*.{go,c,h,cc,cpp,cxx,hh,hpp,hxx,m,mm,s,S,f,F,f90,F90,swig,swigcxx} 2>/dev/null | head -1) && [[ -n $f ]]; then
            echo "$f: an #include leaves the package directory"
            return 1
        fi
    done
}
