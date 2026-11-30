function cdc --description 'pushd into the directory claude is working in within this tmux window'
    # picks one when there are several claudes in the window. see ~/.bin/claude-cwd.sh
    # -a/--all picks from all the dirs claude worked in instead of only its last one
    argparse a/all -- $argv
    or return
    set -l dir (sh ~/.bin/claude-cwd.sh $_flag_all $TMUX_PANE)
    or return
    if test -z "$dir"
        echo 'no claude pane in this tmux window' >&2
        return 1
    end
    pushd $dir
end
