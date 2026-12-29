# Keep an explicit editor set by the user.
case ${EDITOR-} in ''|nano|/usr/bin/nano) export EDITOR=/usr/bin/micro ;; esac
export VISUAL="${VISUAL:-$EDITOR}"
