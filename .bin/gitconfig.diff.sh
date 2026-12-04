#!/usr/bin/env sh

if ! which delta &> /dev/null; then
    exit 0
fi

cat <<EOF
[core]
    pager = delta
[interactive]
    diffFilter = delta --color-only
[delta]
    navigate = true  # use n and N to move between diff sections
    syntax-theme = Monokai Extended Bright
    diff-so-fancy = true
    # diff-so-fancy colors whole lines flat red/green so restore syntax highlighting
    zero-style = syntax
    minus-style = syntax "#70000c"
    minus-non-emph-style = syntax "#70000c"
    minus-emph-style = bold syntax "#a8121a"
    plus-style = syntax "#005000"
    plus-non-emph-style = syntax "#005000"
    plus-emph-style = bold syntax "#007800"
    # git colorMoved emits magenta/cyan (blue/yellow for zebra alternates)
    # so remap to muted red/green, distinct from plain -/+ above
    map-styles = \\
        bold purple => syntax "#4d2222", \\
        bold blue => syntax "#3a1c1a", \\
        bold cyan => syntax "#224022", \\
        bold yellow => syntax "#1c331c"
    # diff-highlight = true
    # side-by-side = true
[merge]
    conflictstyle = diff3
[diff]
    colorMoved = default
    # still detect moved code when it was re-indented
    colorMovedWS = allow-indentation-change
EOF
