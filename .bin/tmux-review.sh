#!/bin/sh
# run a review command (lazygit, nvim diffs) in the dir claude works in as its own cwd stays at
# the session root, otherwise in the pane's own cwd. see claude-cwd.sh for which claude.
# a non claude pane already in a worktree (not the main checkout) stays in it unless -a is given.
# used by the tmux popups (see .tmux.conf) and the lg fish function
# a popup has no TMUX_PANE so take the pane it opened over which is the client's active pane.
# gpg-context.sh needs it to show and flag the window when signing asks for the pin
TMUX_PANE=${TMUX_PANE:-$(tmux display -p '#{pane_id}')}
export TMUX_PANE

# -a/--all picks from all the dirs claude worked in. see claude-cwd.sh
all=
case $1 in
    -a | --all)
        all=$1
        shift
        ;;
esac

here=$(tmux display -p -t "$TMUX_PANE" '#{pane_current_path}')

# a linked worktree has its own git dir apart from the repo's common one
in_worktree() {
    [ -z "$(tmux display -p -t "$TMUX_PANE" '#{@claude_cwd}')" ] || return
    set -- $(git -C "$here" rev-parse --path-format=absolute --git-dir --git-common-dir 2> /dev/null)
    [ $# = 2 ] && [ "$1" != "$2" ]
}

if [ -z "$all" ] && in_worktree; then
    dir=$here
else
    dir=$(sh "$HOME/.bin/claude-cwd.sh" $all "$TMUX_PANE") || exit
    dir=${dir:-$here}
fi
cd "$dir" || exit
exec "$@"
