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

battery_runtime() {
    local bat=$1 history=$2 remaining rate now timestamp sample
    local total minutes
    local -a samples=()

    # Pair energy with power (Wh/W), or charge with current (Ah/A).
    if [[ -r $bat/energy_now && -r $bat/power_now ]]; then
        read -r remaining < "$bat/energy_now" || return 1
        read -r rate < "$bat/power_now" || return 1
    else
        read -r remaining < "$bat/charge_now" || return 1
        read -r rate < "$bat/current_now" || return 1
    fi
    [[ $remaining =~ ^[0-9]+$ && $rate =~ ^[1-9][0-9]*$ ]] || return 1

    # Keep three minutes of readings across i3blocks refreshes.
    now=$(date +%s)
    total=$rate
    if [[ -f $history ]]; then
        while read -r timestamp sample; do
            [[ $timestamp =~ ^[0-9]+$ && $sample =~ ^[1-9][0-9]*$ ]] || continue
            (( timestamp > now - 180 && timestamp < now )) || continue
            samples+=("$timestamp $sample")
            (( total += sample ))
        done < "$history"
    fi
    samples+=("$now $rate")
    [[ -z $history ]] || printf '%s\n' "${samples[@]}" > "$history"

    minutes=$(( (60 * remaining * ${#samples[@]} + total / 2) / total ))
    printf '%dh %02dm left' "$((minutes / 60))" "$((minutes % 60))"
}

separator=""
for bat in /sys/class/power_supply/*; do
    grep -qx Battery "$bat/type" 2>/dev/null || continue
    grep -qx Device "$bat/scope" 2>/dev/null && continue
    grep -qx 0 "$bat/present" 2>/dev/null && continue
    capacity=$(battery_percent "$bat") || continue

    bolt=""
    status=$(cat "$bat/status" 2>/dev/null)
    history=""
    if [[ -n ${XDG_RUNTIME_DIR:-} ]]; then
        history="$XDG_RUNTIME_DIR/i3blocks-battery-${bat##*/}"
    fi
    if [[ $status == Discharging ]]; then
        detail=$(battery_runtime "$bat" "$history" 2>/dev/null) || detail="Time remaining unavailable"
    else
        [[ -f $history ]] && rm -f "$history"
        [[ $status == Charging ]] && bolt=' '
        detail=${status:-Unknown}
    fi
    if [[ ${BLOCK_BUTTON:-} == 1 ]]; then
        notify-send --app-name="Battery" "Battery ${bat##*/} · $capacity%" "$detail" >/dev/null 2>&1
    fi
    printf "%s<span size='large'>%s</span> %s%%%s" "$separator" "$(battery_icon "$capacity")" "$capacity" "$bolt"
    separator="  "
done
[[ -z "$separator" ]] || echo
