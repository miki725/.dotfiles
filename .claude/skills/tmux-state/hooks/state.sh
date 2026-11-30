#!/bin/sh
# set @claude on the tmux window: running, waiting, background, idle or clear
# each claude keeps its own state in the @claude_state pane option and the window shows
# the loudest of them so several claudes can share a window
# waiting is only for when input is definitely needed and also rings the bell to get attention.
# otherwise when turn ends only ring the bell as claude might be just done
# which clears on visiting the window unlike @claude
# also keep the dir claude works in (its last worktree) in the @claude_cwd pane option so other panes can follow it
# and the unique dirs it worked in, most recent first, in @claude_cwds
[ -n "$TMUX" ] || exit 0

input=$(cat)

bell() {
    printf '\a' > "$(tmux display -p -t "$TMUX_PANE" '#{pane_tty}')"
}

common_dir() {
    git -C "$1" rev-parse --path-format=absolute --git-common-dir 2> /dev/null
}

# linked worktrees have their own git dir while the main checkout uses the common one
is_worktree() {
    [ "$(git -C "$1" rev-parse --absolute-git-dir 2> /dev/null)" != "$(common_dir "$1")" ]
}

# claude only reads under ~/.* (plugins, caches, tool configs) for reference so ignore those
# unless the session itself is in there
hidden() {
    case "$1" in
        ("$HOME"/.*)
            case "$CLAUDE_PROJECT_DIR" in
                ("$HOME"/.*) return 1 ;;
            esac
            ;;
        (*) return 1 ;;
    esac
}

# claude mostly works in worktrees or other repos via absolute paths while its cwd stays at the session root
# so follow the last other repo (worktrees are their own) mentioned in tool input
# and ignore cwd when its the session root as claude often resets back to it
track_cwd() {
    cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2> /dev/null)
    [ -n "$cwd" ] || return
    root=$(git -C "$cwd" rev-parse --show-toplevel 2> /dev/null || printf '%s' "$cwd")
    repos=$(
        printf '%s' "$input" \
            | jq -r '.tool_input // {} | .file_path, .notebook_path, .path, .command | strings' 2> /dev/null \
            | grep -oE "[^[:space:]\"'=:;&|<>()]*/[^[:space:]\"'=:;&|<>()]*" \
            | while read -r path; do
                case "$path" in
                    (/*) ;;
                    (\~/*) path="$HOME/${path#\~/}" ;;
                    (*) path="$cwd/$path" ;;
                esac
                # closest existing dir as the path can be a file or not created yet
                while [ -n "$path" ] && [ ! -d "$path" ]; do
                    path=${path%/*}
                done
                [ -n "$path" ] && printf '%s\n' "$path"
            done \
            | awk '!seen[$0]++' \
            | while read -r dir; do
                git -C "$dir" rev-parse --show-toplevel 2> /dev/null
            done \
            | while read -r top; do
                # dotfiles repo in $HOME contains everything so only stray reads would land there
                [ "$top" != "$root" ] && [ "$top" != "$HOME" ] && ! hidden "$top" && printf '%s\n' "$top"
            done
    )
    prev=$(tmux display -p -t "$TMUX_PANE" '#{@claude_cwd}')
    # forget a removed worktree as popups in a missing dir open in $HOME instead
    [ -d "$prev" ] || prev=
    repo=$(printf '%s\n' "$repos" | tail -n 1)
    # claude goes back to the main checkout only for repo wide commands like gh pr create
    # so stay in the worktree of the same repo from earlier in the tool input or from before
    if [ -n "$repo" ] && ! is_worktree "$repo"; then
        worktree=$(
            printf '%s\n%s\n' "$prev" "$repos" \
                | while read -r top; do
                    [ -n "$top" ] && is_worktree "$top" \
                        && [ "$(common_dir "$top")" = "$(common_dir "$repo")" ] && printf '%s\n' "$top"
                done \
                | tail -n 1
        )
        [ -n "$worktree" ] && repo=$worktree
    fi
    if [ -n "$repo" ]; then
        dir=$repo
    # cwd only says something when claude moved away from the session root
    elif [ -z "$prev" ] || { [ "$cwd" != "$CLAUDE_PROJECT_DIR" ] && ! hidden "$cwd"; }; then
        dir=$cwd
    else
        return
    fi
    [ "$dir" = "$prev" ] && return
    tmux set -p -t "$TMUX_PANE" @claude_cwd "$dir"
    # tab separated as option values are single line in resurrect.sh saves
    cwds=$(
        { printf '%s\n' "$dir"; tmux display -p -t "$TMUX_PANE" '#{@claude_cwds}' | tr '\t' '\n'; } \
            | awk 'NF && !seen[$0]++' \
            | while read -r old; do
                [ -d "$old" ] && printf '%s\n' "$old"
            done \
            | head -n 20 \
            | paste -s -d '\t' -
    )
    tmux set -p -t "$TMUX_PANE" @claude_cwds "$cwds"
}

case "$1" in
    tool)
        # these tools wait for an answer
        if printf '%s' "$input" | jq -e '.hook_event_name == "PreToolUse" and (.tool_name == "AskUserQuestion" or .tool_name == "ExitPlanMode")' > /dev/null 2>&1; then
            state=waiting
        # tool calls from subagents dont mean main claude is busy as it can be waiting on them in background
        elif printf '%s' "$input" | jq -e '.agent_id' > /dev/null 2>&1; then
            exit 0
        else
            state=running
        fi
        ;;
    stop)
        # turn ended but background work can still wake claude up
        # except artifact watches which are armed on every publish and never finish
        if printf '%s' "$input" | jq -e '((.background_tasks // []) | map(select((.description // "") | startswith("live updates for artifact") | not))) + (.session_crons // []) | length > 0' > /dev/null 2>&1; then
            state=background
        else
            state=idle
            bell
        fi
        ;;
    start)
        # remember conversation on the pane so tmux-resurrect can resume it. see resurrect.sh
        session=$(printf '%s' "$input" | jq -r '.session_id // empty' 2> /dev/null)
        [ -n "$session" ] && tmux set -p -t "$TMUX_PANE" @claude_session "$session"
        state=idle
        ;;
    *)
        state=$1
        ;;
esac

[ "$state" = waiting ] && bell

if [ "$state" = clear ]; then
    tmux set -pu -t "$TMUX_PANE" @claude_state
    tmux set -pu -t "$TMUX_PANE" @claude_session
    # /clear starts a new session right away which usually continues in the same worktree
    if ! printf '%s' "$input" | jq -e '.reason == "clear"' > /dev/null 2>&1; then
        tmux set -pu -t "$TMUX_PANE" @claude_cwd
        tmux set -pu -t "$TMUX_PANE" @claude_cwds
    fi
else
    tmux set -p -t "$TMUX_PANE" @claude_state "$state"
    track_cwd
fi

# same order as the claude picker in .tmux.conf
loudest=$(
    tmux list-panes -t "$TMUX_PANE" -F '#{@claude_state}' \
        | awk '
            BEGIN { rank["waiting"] = 4; rank["background"] = 3; rank["running"] = 2; rank["idle"] = 1 }
            rank[$0] > best { best = rank[$0]; state = $0 }
            END { print state }
        '
)
if [ -n "$loudest" ]; then
    tmux set -w -t "$TMUX_PANE" @claude "$loudest"
else
    tmux set -wu -t "$TMUX_PANE" @claude
fi
