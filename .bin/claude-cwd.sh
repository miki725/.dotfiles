#!/bin/sh
# print the dir claude works in for a tmux pane (default: the current one) from @claude_cwd
# which the tmux-state claude plugin hooks set on claude panes.
# a claude pane uses its own while other panes use the claudes in their window and pick one
# with fzf when there are several. full screen fzf uses the alternate screen so the pane's
# history is left as is unlike --height (set in FZF_DEFAULT_OPTS) which leaves blank lines.
# prints nothing when there is none and fails when the pick is cancelled.
# -a/--all picks from all the dirs claude worked in (@claude_cwds, most recent first) instead.
# used by the cdc fish function and tmux-review.sh
format='#{@claude_cwd}'
case $1 in
    -a | --all)
        # @claude_cwd for claudes started before @claude_cwds existed
        format='#{?#{@claude_cwds},#{@claude_cwds},#{@claude_cwd}}'
        shift
        ;;
esac
pane=${1:-$TMUX_PANE}

# dirs of removed worktrees can linger until claude's next hook
existing() {
    while read -r dir; do
        [ -n "$dir" ] && [ -d "$dir" ] && printf '%s\n' "$dir"
    done
}

# @claude_cwds is tab separated
dirs=$(tmux display -p -t "$pane" "$format" | tr '\t' '\n' | existing)
if [ -z "$dirs" ]; then
    dirs=$(tmux list-panes -t "$pane" -F "$format" | tr '\t' '\n' | existing | awk '!seen[$0]++')
fi
case $(printf '%s' "$dirs" | grep -c '') in
    0) ;;
    1) printf '%s\n' "$dirs" ;;
    *) printf '%s\n' "$dirs" | fzf --no-height ;;
esac
