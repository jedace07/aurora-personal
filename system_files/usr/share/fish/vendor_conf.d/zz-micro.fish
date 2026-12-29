if not set -q EDITOR; or contains -- "$EDITOR" nano /usr/bin/nano
    set -gx EDITOR /usr/bin/micro
end
if not set -q VISUAL
    set -gx VISUAL "$EDITOR"
end
