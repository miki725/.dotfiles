#!/usr/bin/env sh
# Remove worktrees and their local branches.
#
# Each worktree is named by its path, directory name or branch. One with
# uncommitted changes lists them and asks before throwing them away, unless
# --force is given.
#
# usage: git worktree-rm [-f|--force] <worktree>...

set -eu

force=
for arg; do
    case $arg in
        -f | --force) force=1 ;;
        -h | --help)
            sed -n '2,/^$/s/^# \{0,1\}//p' "$0"
            exit 0
            ;;
        -*)
            echo "unknown argument: $arg" >&2
            exit 2
            ;;
    esac
done

here=$(pwd -P)
color=never
[ ! -t 1 ] || color=always
list=$(git worktree list --porcelain)
status=0

# set $path and $branch to the linked worktree named by $1
find_worktree() {
    want=$1
    # git runs aliases from the top level, GIT_PREFIX is where they were typed
    if [ -d "${GIT_PREFIX:-}$want" ]; then
        want=$(cd "${GIT_PREFIX:-}$want" && pwd -P)
    fi
    main_seen=
    p='' b=''
    path='' branch=''
    while IFS= read -r line; do
        case $line in
            "worktree "*) p=${line#worktree } ;;
            "branch "*) b=${line#branch refs/heads/} ;;
            "")
                if [ -z "$main_seen" ]; then
                    main_seen=1
                elif [ "$p" = "$want" ] || [ "${p##*/}" = "$want" ] || [ "$b" = "$want" ]; then
                    path=$p
                    branch=$b
                    return 0
                fi
                p='' b=''
                ;;
        esac
    done <<EOF
$list

EOF
    return 1
}

remove() {
    if ! find_worktree "$1"; then
        echo "no worktree named $1" >&2
        return 1
    fi
    if [ "$path" = "$here" ]; then
        echo "$path is the current worktree" >&2
        return 1
    fi

    changes=$(git -C "$path" -c color.status="$color" status --short 2>/dev/null || true)
    if [ -n "$changes" ] && [ -z "$force" ]; then
        echo "$path has uncommitted changes:"
        printf '%s\n' "$changes" | awk '
            NR <= 20 { print "    " $0 }
            END { if (NR > 20) printf "    ... and %d more\n", NR - 20 }'
        printf 'throw them away and remove it? [y/N] '
        read -r answer </dev/tty
        case $answer in y | Y | yes) ;; *) return 1 ;; esac
    fi

    git worktree remove --force "$path"
    echo "removed $path"
    if [ -n "$branch" ]; then
        git branch -D "$branch"
    fi
}

for arg; do
    case $arg in -*) continue ;; esac
    remove "$arg" || status=1
done
exit "$status"
