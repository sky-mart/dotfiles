#!/usr/bin/env bash

battery_percent() {
    local bat=$1 capacity unit now full
    capacity=$(cat "$bat/capacity" 2>/dev/null)
    if [[ "$capacity" =~ ^(100|[1-9]?[0-9])$ ]]; then
        echo "$capacity"
        return
    fi

    for unit in energy charge; do
        now=$(cat "$bat/${unit}_now" 2>/dev/null) || continue
        full=$(cat "$bat/${unit}_full" 2>/dev/null) || continue
        [[ "$now" =~ ^[0-9]+$ && "$full" =~ ^[1-9][0-9]*$ ]] || continue
        if (( now >= full )); then
            echo 100
        else
            echo $(( (100 * now + full / 2) / full ))
        fi
        return
    done
    return 1
}

battery_icon() {
    if (( $1 >= 90 )); then
        echo ''
    elif (( $1 >= 60 )); then
        echo ''
    elif (( $1 >= 40 )); then
        echo ''
    elif (( $1 >= 15 )); then
        echo ''
    else
        echo ''
    fi
}

separator=""
for bat in /sys/class/power_supply/*; do
    grep -qx Battery "$bat/type" 2>/dev/null || continue
    grep -qx Device "$bat/scope" 2>/dev/null && continue
    grep -qx 0 "$bat/present" 2>/dev/null && continue
    capacity=$(battery_percent "$bat") || continue

    bolt=""
    grep -qx Charging "$bat/status" 2>/dev/null && bolt=' '
    printf "%s<span size='large'>%s</span> %s%%%s" "$separator" "$(battery_icon "$capacity")" "$capacity" "$bolt"
    separator="  "
done
[[ -z "$separator" ]] || echo
