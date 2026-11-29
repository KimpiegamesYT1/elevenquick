#!/bin/sh
# Eleven Quick Settings - helper script.
# Reads system state and performs actions so the QML side stays simple.
# Usage: eqs.sh <command> [arg]

has() { command -v "$1" >/dev/null 2>&1; }

SB=org.kde.ScreenBrightness

displays() {
    busctl --user get-property $SB /org/kde/ScreenBrightness $SB DisplaysDBusNames 2>/dev/null \
        | tr ' ' '\n' | sed -n 's/^"\(.*\)"$/\1/p'
}

dprop() {
    busctl --user get-property $SB "/org/kde/ScreenBrightness/$1" $SB.Display "$2" 2>/dev/null \
        | awk '{print $2}'
}

state() {
    dark="$1"

    # --- Network / Wi-Fi / airplane (NetworkManager) ---
    if has nmcli; then
        echo nethw=1
        echo airplanehw=1
        if nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi; then echo wifihw=1; else echo wifihw=0; fi
        if [ "$(nmcli radio wifi 2>/dev/null)" = enabled ]; then echo wifi=1; else echo wifi=0; fi
        if [ "$(nmcli -t -f WIFI,WWAN radio 2>/dev/null)" = "disabled:disabled" ]; then echo airplane=1; else echo airplane=0; fi
        echo "net=$(nmcli -t -f TYPE,NAME connection show --active 2>/dev/null \
            | grep -E '^(802-3-ethernet|802-11-wireless|gsm|bluetooth):' | head -n1)"
    else
        echo nethw=0; echo wifihw=0; echo airplanehw=0
    fi

    # --- Bluetooth ---
    if has bluetoothctl; then
        out=$(timeout 2 bluetoothctl show 2>/dev/null)
        if echo "$out" | grep -q '^Controller'; then echo bthw=1; else echo bthw=0; fi
        if echo "$out" | grep -q 'Powered: yes'; then echo bt=1; else echo bt=0; fi
    else
        echo bthw=0
    fi

    # --- Night light / dark mode ---
    if has kreadconfig6; then
        if [ "$(kreadconfig6 --file kwinrc --group NightColor --key Active --default false)" = true ]; then
            echo night=1; else echo night=0; fi
        cur=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)
        if [ -n "$dark" ] && [ "$cur" = "$dark" ]; then echo dark=1; else echo dark=0; fi
        echo "scheme=$cur"
    fi

    # --- Power saver ---
    if has powerprofilesctl; then
        echo saverhw=1
        if [ "$(powerprofilesctl get 2>/dev/null)" = power-saver ]; then echo saver=1; else echo saver=0; fi
    else
        echo saverhw=0
    fi

    # --- Brightness (Plasma 6.2+ org.kde.ScreenBrightness) ---
    d=$(displays | head -n1)
    if [ -n "$d" ]; then
        b=$(dprop "$d" Brightness); m=$(dprop "$d" MaxBrightness)
        if [ -n "$b" ] && [ -n "$m" ] && [ "$m" -gt 0 ] 2>/dev/null; then
            echo brighthw=1
            echo "bright=$(( (b * 100 + m / 2) / m ))"
        else
            echo brighthw=0
        fi
    else
        echo brighthw=0
    fi

    # --- Battery ---
    for p in /sys/class/power_supply/BAT*; do
        if [ -r "$p/capacity" ]; then
            echo "bat=$(cat "$p/capacity")"
            case "$(cat "$p/status" 2>/dev/null)" in
                Charging|Full) echo charging=1 ;;
                *) echo charging=0 ;;
            esac
            break
        fi
    done

    # --- Audio fallback (only used if the Plasma audio module is unavailable) ---
    if has wpctl; then
        v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -n "$v" ]; then
            echo "vol=$(echo "$v" | awk '{print $2}')"
            case "$v" in *MUTED*) echo mute=1 ;; *) echo mute=0 ;; esac
        fi
        m=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)
        if [ -n "$m" ]; then
            case "$m" in *MUTED*) echo micmute=1 ;; *) echo micmute=0 ;; esac
        fi
    fi
}

case "$1" in
    state)
        state "$2" ;;
    wifi)
        nmcli radio wifi "$2" ;;
    bt)
        if [ "$2" = on ]; then
            rfkill unblock bluetooth 2>/dev/null
            timeout 5 bluetoothctl power on
        else
            timeout 5 bluetoothctl power off
        fi ;;
    airplane)
        if [ "$2" = on ]; then
            nmcli radio all off
            timeout 5 bluetoothctl power off >/dev/null 2>&1
        else
            nmcli radio all on
            rfkill unblock all 2>/dev/null
        fi ;;
    night)
        v=false; [ "$2" = on ] && v=true
        kwriteconfig6 --notify --file kwinrc --group NightColor --key Active "$v"
        busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 ;;
    scheme)
        plasma-apply-colorscheme "$2" ;;
    saver)
        if [ "$2" = on ]; then powerprofilesctl set power-saver; else powerprofilesctl set balanced; fi ;;
    brightness)
        pct=$2
        for d in $(displays); do
            m=$(dprop "$d" MaxBrightness)
            [ -n "$m" ] || continue
            busctl --user call $SB "/org/kde/ScreenBrightness/$d" $SB.Display SetBrightness iu $(( pct * m / 100 )) 1
        done ;;
    vol)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ "$2%" ;;
    mute)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    micmute)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
    run)
        sh -c "$2" ;;
    check)
        if sh -c "$2" >/dev/null 2>&1; then echo 1; else echo 0; fi ;;
    launch)
        setsid -f sh -c "$2" >/dev/null 2>&1 </dev/null ;;
    logout)
        busctl --user call org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt promptAll ;;
esac
