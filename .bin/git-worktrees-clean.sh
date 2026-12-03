#!/usr/bin/env sh
# Remove worktrees whose work already landed in the default branch.
#
# A worktree is removed when it is clean (no modified or untracked files) and
# either its HEAD is already in the default branch (nothing of its own), or its
# branch has a merged GitHub PR and HEAD has no commits past what that PR
# merged. Its local branch is deleted with it. Everything else is kept and
# listed with the reason. Kept worktrees that are merged but have uncommitted
# changes list those changes; --lazygit opens each of them in lazygit instead,
# and once it quits checks the worktree again, so discarding or stashing the
# changes there lets it be removed.
#
# usage: git worktrees-clean [-n|--dry-run] [-y|--yes] [-l|--lazygit] [--no-fetch]

set -eu

dry_run=
yes=
lazygit=
fetch=1
for arg; do
    case $arg in
        -n | --dry-run) dry_run=1 ;;
        -y | --yes) yes=1 ;;
        -l | --lazygit) lazygit=1 ;;
        --no-fetch) fetch= ;;
        -h | --help)
            sed -n '2,/^$/s/^# \{0,1\}//p' "$0"
            exit 0
            ;;
        *)
            echo "unknown argument: $arg" >&2
            exit 2
            ;;
    esac
done

git worktree prune

if [ -n "$fetch" ]; then
    git fetch --quiet --prune origin || echo "warning: fetch failed, using local refs" >&2
fi

default=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)
if [ -z "$default" ]; then
    default=$(git default-branch)
    if git rev-parse --verify --quiet "origin/$default" >/dev/null; then
        default="origin/$default"
    fi
fi

have_gh=
if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 && gh repo view >/dev/null 2>&1; then
    have_gh=1
fi

here=$(pwd -P)
color=never
[ ! -t 1 ] || color=always
if [ -n "$lazygit" ] && ! command -v lazygit >/dev/null 2>&1; then
    echo "lazygit not found" >&2
    exit 1
fi
reviewed=
tab=$(printf '\t')
# one "path<tab>branch" line per worktree to remove
plan=
count=0

# merged PR head for a branch as "oid #number", or nothing
merged_pr_head() {
    [ -n "$have_gh" ] || return 0
    gh pr list --head "$1" --state merged --limit 1 \
        --json headRefOid,number --jq '.[] | "\(.headRefOid) #\(.number)"' 2>/dev/null || true
}

keep() {
    printf '  keep    %-45s %s\n' "$name" "$1"
}

# uncommitted changes in $path, indented under its keep line and capped at
# $max_changes files
max_changes=20
show_changes() {
    git -C "$path" -c color.status="$color" status --short \
        | awk -v max="$max_changes" '
            NR <= max { print "            " $0 }
            END { if (NR > max) printf "            ... and %d more (-l to review)\n", NR - max }'
}

# decide on the worktree described by $path, $head, $branch and $locked
consider() {
    name=${branch:-"${path##*/} (detached)"}

    if [ -n "$locked" ]; then
        keep "locked"
        return
    fi
    if [ ! -d "$path" ]; then
        keep "missing directory"
        return
    fi
    case "$here/" in "$path"/*)
        keep "current directory"
        return
        ;;
    esac

    if git merge-base --is-ancestor "$head" "$default"; then
        why="in $default"
    elif [ -n "$branch" ]; then
        pr=$(merged_pr_head "$branch")
        if [ -z "$pr" ]; then
            keep "not merged"
            return
        fi
        oid=${pr% *}
        num=${pr#* }
        if ! git cat-file -e "$oid^{commit}" 2>/dev/null \
            || ! git merge-base --is-ancestor "$head" "$oid"; then
            keep "commits after PR $num merged"
            return
        fi
        why="PR $num merged"
    else
        keep "detached, not in $default"
        return
    fi

    if [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]; then
        if [ -n "$lazygit" ] && [ -z "$reviewed" ]; then
            printf '  review  %-45s %s\n' "$name" "$why, but uncommitted changes"
            lazygit --path "$path" </dev/tty >/dev/tty
            # lazygit may have committed or switched branches
            head=$(git -C "$path" rev-parse HEAD)
            branch=$(git -C "$path" symbolic-ref --quiet --short HEAD || true)
            reviewed=1
            consider
            reviewed=
            return
        fi
        keep "$why, but uncommitted changes"
        show_changes
        return
    fi

    printf '  remove  %-45s %s\n' "$name" "$why"
    plan="$plan$path$tab$branch
"
    count=$((count + 1))
}

echo "checking worktrees against $default${have_gh:+ and GitHub PRs}"
main_seen=
path='' head='' branch='' locked=''
# heredoc instead of a pipe so the loop runs in this shell and keeps $plan
while IFS= read -r line; do
    case $line in
        "worktree "*) path=${line#worktree } ;;
        "HEAD "*) head=${line#HEAD } ;;
        "branch "*) branch=${line#branch refs/heads/} ;;
        locked*) locked=1 ;;
        bare)
            main_seen=1
            path=
            ;;
        "")
            if [ -z "$main_seen" ]; then
                main_seen=1
            elif [ -n "$path" ]; then
                consider
            fi
            path='' head='' branch='' locked=''
            ;;
    esac
done <<EOF
$(git worktree list --porcelain)

EOF

if [ "$count" -eq 0 ]; then
    echo "nothing to clean"
    exit 0
fi
[ -z "$dry_run" ] || exit 0

if [ -z "$yes" ]; then
    printf 'remove %s worktree(s) and their branches? [y/N] ' "$count"
    read -r answer </dev/tty
    case $answer in y | Y | yes) ;; *) exit 1 ;; esac
fi

printf '%s' "$plan" | while IFS="$tab" read -r path branch; do
    git worktree remove "$path"
    if [ -n "$branch" ]; then
        git branch --quiet -D "$branch"
    fi
    echo "removed $path"
done
