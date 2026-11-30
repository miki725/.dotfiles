function lg --wraps lazygit --description 'lazygit in the repo claude is working in within this tmux window, otherwise here'
    # same dir as the C-g tmux popup. see ~/.bin/tmux-review.sh
    # stays in the worktree this shell is in, if any
    # -a/--all picks from all the dirs claude worked in. other args go to lazygit
    argparse -i a/all -- $argv
    or return
    if set -q TMUX
        sh ~/.bin/tmux-review.sh $_flag_all lazygit $argv
    else
        lazygit $argv
    end
end
