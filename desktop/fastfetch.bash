# Animate the bare interactive command. Preserve flags and redirected output.
fastfetch() {
    if (( $# )) || [[ ! -t 1 || ${TERM:-dumb} == dumb || -n ${NO_COLOR:-} ]]; then
        command fastfetch "$@"
        return
    fi

    local filled remainder
    for filled in '━━' '━━━━' '━━━━━━' '━━━━━━━━' '━━━━━━━━━━'; do
        remainder='──────────'
        printf '\r\033[95m◈ ORBIT\033[0m  \033[96m%s\033[90m%s\033[0m' \
            "$filled" "${remainder:${#filled}}"
        sleep 0.055
    done
    printf '\r\033[2K'

    if (( ${COLUMNS:-80} < 72 )); then
        command fastfetch --logo none
    else
        command fastfetch
    fi
}
