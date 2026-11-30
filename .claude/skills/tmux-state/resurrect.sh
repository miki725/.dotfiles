#!/bin/sh
# tmux-resurrect hooks to resume claude conversations in the same panes
# save: dump @claude_session and @claude_cwds pane options (set by hooks/state.sh) next to the resurrect save
# restore: run claude --resume in each restored pane which is still sitting at a shell prompt
# and put back @claude_cwds and @claude_cwd (its first dir) as on resume claude only knows its session root
# session:window.pane targets are stable across resurrect unlike pane ids
file=${XDG_STATE_HOME:-$HOME/.local/state}/tmux/claude-sessions
tab=$(printf '\t')

case "$1" in
    layout)
        # $2 is the resurrect save file. drop gopass commands and titles from panes
        # so secret names or decrypted temp paths are neither saved nor rerun on restore
        awk -F '\t' -v OFS='\t' '$1 == "pane" { for (i = 7; i <= NF; i++) if ($i ~ /gopass/) $i = ($i ~ /^:/) ? ":" : "" } 1' \
            "$2" > "$2.tmp" && mv "$2.tmp" "$2"
        ;;
    save)
        mkdir -p "$(dirname "$file")"
        # tab separated as dirs and session names can have spaces. cwds last as they can be empty and are tab separated too.
        # panes without claude start with a tab. @claude_cwd for panes whose claude started before @claude_cwds existed
        tmux list-panes -a -F "#{@claude_session}$tab#{session_name}:#{window_index}.#{pane_index}$tab#{?#{@claude_cwds},#{@claude_cwds},#{@claude_cwd}}" \
            | grep -v "^$tab" > "$file.tmp"
        mv "$file.tmp" "$file"
        ;;
    restore)
        [ -f "$file" ] || exit 0
        while IFS=$tab read -r session target cwds; do
            case "$(tmux display -p -t "$target" '#{pane_current_command}' 2> /dev/null)" in
                zsh | bash | sh | fish)
                    if [ -n "$cwds" ]; then
                        tmux set -p -t "$target" @claude_cwd "${cwds%%"$tab"*}"
                        tmux set -p -t "$target" @claude_cwds "$cwds"
                    fi
                    tmux send-keys -t "$target" "claude --resume $session" Enter
                    ;;
            esac
        done < "$file"
        ;;
esac
