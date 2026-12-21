#!/bin/sh
# Eleven Quick Settings - helper script.
# The widget reads system state through Plasma's own modules. This script does
# a few actions that have no module, and reads state only as a fallback on
# systems where one of those modules is missing.
# Usage: eqs.sh <command> [arg]
# "run" and "check" take the user's command from $EQS_CMD (or from [arg]).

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

# Whole USB storage drives (not their partitions), e.g. /dev/sda.
usb_disks() {
    # Size 0 is a card reader with no card in it.
    lsblk -dnbrpo PATH,TRAN,TYPE,SIZE 2>/dev/null | awk '$2 == "usb" && $3 == "disk" && $4 > 0 {print $1}' |
    while read -r d; do
        # The system itself can run from USB: never offer to eject that drive.
        # (Raw output writes the newline between two mount points as \x0a.)
        lsblk -nrpo MOUNTPOINTS "$d" 2>/dev/null | sed 's/\\x0a/\n/g' \
            | grep -Eq '^(/|/(boot|home|usr|var|nix|cdrom)(/.*)?|/run/(live|archiso|initramfs|miso)(/.*)?|\[SWAP\])$' || echo "$d"
    done
}

# Fallback state. $1 = space-separated sections to read, $2 = dark scheme name.
state() {
    for s in $1; do
        case "$s" in
        net)
            if has nmcli; then
                echo nethw=1; echo airplanehw=1
                if nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi; then echo wifihw=1; else echo wifihw=0; fi
                radio=$(nmcli -t -f WIFI,WWAN radio 2>/dev/null)
                case "$radio" in enabled:*) echo wifi=1 ;; *) echo wifi=0 ;; esac
                if [ "$radio" = "disabled:disabled" ]; then echo airplane=1; else echo airplane=0; fi
                act=$(nmcli -t -f TYPE,NAME connection show --active 2>/dev/null)
                echo "net=$(printf '%s\n' "$act" | grep -E '^(802-3-ethernet|802-11-wireless|gsm|bluetooth):' | head -n1)"
                echo "vpn=$(printf '%s\n' "$act" | grep -E '^(vpn|wireguard):' | head -n1 | cut -d: -f2-)"
            else
                echo nethw=0; echo wifihw=0; echo airplanehw=0
            fi ;;
        bt)
            if has bluetoothctl; then
                out=$(timeout 2 bluetoothctl show 2>/dev/null)
                if echo "$out" | grep -q '^Controller'; then echo bthw=1; else echo bthw=0; fi
                if echo "$out" | grep -q 'Powered: yes'; then echo bt=1; else echo bt=0; fi
            else
                echo bthw=0
            fi ;;
        night)
            if has kreadconfig6; then
                if [ "$(kreadconfig6 --file kwinrc --group NightColor --key Active --default false)" = true ]; then
                    echo night=1; else echo night=0; fi
            fi ;;
        dark)
            if has kreadconfig6; then
                cur=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)
                if [ -n "$2" ] && [ "$cur" = "$2" ]; then echo dark=1; else echo dark=0; fi
            fi ;;
        saver)
            # power-profiles-daemon and tuned-ppd both serve this D-Bus API.
            p=$(busctl --system --timeout=2 get-property net.hadess.PowerProfiles /net/hadess/PowerProfiles \
                net.hadess.PowerProfiles ActiveProfile 2>/dev/null)
            if [ -n "$p" ]; then
                echo saverhw=1
                if [ "$p" = 's "power-saver"' ]; then echo saver=1; else echo saver=0; fi
            else
                echo saverhw=0
            fi ;;
        bright)
            d=$(displays | head -n1)
            b=""; m=""
            if [ -n "$d" ]; then b=$(dprop "$d" Brightness); m=$(dprop "$d" MaxBrightness); fi
            if [ -n "$b" ] && [ -n "$m" ] && [ "$m" -gt 0 ] 2>/dev/null; then
                echo brighthw=1
                echo "bright=$(( (b * 100 + m / 2) / m ))"
            else
                echo brighthw=0
            fi ;;
        bat)
            # Not every laptop calls it BAT0, and some have two: take the average.
            n=0; sum=0; charging=0
            for p in /sys/class/power_supply/*; do
                [ "$(cat "$p/type" 2>/dev/null)" = Battery ] || continue
                [ "$(cat "$p/scope" 2>/dev/null)" = Device ] && continue    # mouse, controller
                c=$(cat "$p/capacity" 2>/dev/null)
                [ -n "$c" ] || continue
                n=$((n + 1)); sum=$((sum + c))
                [ "$(cat "$p/status" 2>/dev/null)" = Charging ] && charging=1
            done
            if [ $n -gt 0 ]; then echo "bat=$((sum / n))"; echo "charging=$charging"; fi
            # Charger present (also when full and not charging)
            for p in /sys/class/power_supply/*; do
                [ "$(cat "$p/type" 2>/dev/null)" = Mains ] || continue
                [ "$(cat "$p/online" 2>/dev/null)" = 1 ] && { echo ac=1; break; }
            done ;;
        audio)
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
            fi ;;
        esac
    done
}

# Address to ping for an active VPN ($1 = connection UUID). Public VPN endpoints
# usually drop pings, so this looks for the server's address inside the tunnel:
# the gateway, a private DNS server, or the .1 of our own tunnel subnet.
# Prints ip=<first one that answers>, or nothing when none does.
vpnip() {
    info=$(nmcli -t -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS connection show "$1" 2>/dev/null)
    own=$(printf '%s\n' "$info" | sed -n 's/^IP4\.ADDRESS[^:]*://p' | head -n1 | cut -d/ -f1)
    {
        printf '%s\n' "$info" | sed -n 's/^IP4\.GATEWAY:\([0-9]\)/\1/p'
        printf '%s\n' "$info" | sed -n 's/^IP4\.DNS[^:]*://p' \
            | grep -E '^(10|192\.168|172\.(1[6-9]|2[0-9]|3[01])|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7]))\.'
        [ -n "$own" ] && echo "${own%.*}.1"
    } | awk -v own="$own" '$0 != "" && $0 != "0.0.0.0" && $0 != own && !seen[$0]++' |
    while read -r ip; do
        if ping -c1 -W1 -n "$ip" >/dev/null 2>&1; then echo "ip=$ip"; break; fi
    done
}

# Interfaces with a default route, the preferred one first: "route=<name>" lines.
routes() {
    { ip -4 route show default; ip -6 route show default; } 2>/dev/null | awk '
        { dev = ""; m = 0
          for (i = 1; i < NF; i++) { if ($i == "dev") dev = $(i + 1); if ($i == "metric") m = $(i + 1) }
          if (dev != "") print m, dev }' | sort -s -n -k1,1 | awk '!seen[$2]++ { print "route=" $2 }'
}

# LAN address and, for Wi-Fi, frequency (MHz) of the connected interface $1.
wifiinfo() {
    echo "lan=$(nmcli -g IP4.ADDRESS device show "$1" 2>/dev/null | cut -d/ -f1 | cut -d' ' -f1 | head -n1)"
    echo "freq=$(nmcli -t -f IN-USE,FREQ device wifi list ifname "$1" --rescan no 2>/dev/null \
        | sed -n 's/^\*:\([0-9]*\).*/\1/p' | head -n1)"
}

# Wi-Fi networks whose every access point offers only outdated security:
# prints "<WPA|TKIP><TAB><ssid>" lines. Uses the last scan, never rescans.
wifisec() {
    nmcli -t -f SSID,WPA-FLAGS,RSN-FLAGS device wifi list --rescan no 2>/dev/null | awk '
        { gsub(/\\:/, "\001"); n = split($0, f, ":"); if (n < 3) next
          s = f[1]; gsub(/\001/, ":", s); if (s == "") next
          w = ""
          if (f[3] != "(none)" && f[3] != "") {
              if (f[3] ~ /pair_tkip/ && f[3] !~ /pair_(ccmp|gcmp)/) w = "TKIP"
          } else if (f[2] != "(none)" && f[2] != "") w = "WPA"
          if (!(s in weak)) weak[s] = w
          else if (w == "") weak[s] = "" }
        END { for (s in weak) if (weak[s] != "") printf "%s\t%s\n", weak[s], s }'
    # Wi-Fi generation per SSID (best access point): "G6"/"G7". iw reads the
    # kernel's cached scan, no root needed. SSIDs keep iw's \xNN escapes.
    command -v iw >/dev/null 2>&1 || return 0
    for dev in $(iw dev 2>/dev/null | awk '$1 == "Interface" { print $2 }'); do
        iw dev "$dev" scan dump 2>/dev/null
    done | awk '
        function done_bss() { if (s != "" && g > best[s]) best[s] = g }
        /^BSS / { done_bss(); s = ""; g = 0; next }
        /^\tSSID: / { s = substr($0, 8); next }
        /^\t(HE|EHT) capabilities:/ { v = ($0 ~ /EHT/) ? 7 : 6; if (v > g) g = v }
        END { done_bss(); for (s in best) if (best[s] >= 6) printf "G%d\t%s\n", best[s], s }'
}

# AI power mode: is a game running, and how busy is the CPU?
# $1 = extra process patterns from the settings (extended regex, may be empty).
# $2 = 0 skips looking for games, which means listing every process.
# Prints game=0/1 and load=<1-minute load per CPU core>.
activity() {
    game=0
    [ "$2" = 0 ] || find_game "$1"
    echo "game=$game"
    read -r l1 _ < /proc/loadavg
    awk -v l="$l1" -v n="$(nproc 2>/dev/null || echo 1)" 'BEGIN { printf "load=%.2f\n", l / n }'
}

# Sets game=1 when one is running; $1 as for activity.
find_game() {
    # Steam (reaper SteamLaunch), Lutris, gamescope, and Windows games under
    # Wine/Proton (Heroic, Bottles, ...): any .exe that isn't Wine's own plumbing.
    pat='SteamLaunch AppId=[0-9]|lutris-wrapper|(^|/)gamescope( |$)|\.exe( |$)'
    [ -n "$1" ] && pat="$pat|$1"
    skip='(wineserver|services|explorer|winedevice|plugplay|svchost|rpcss|conhost|start|wineboot|winemenubuilder|rundll32|tabtip|steamwebhelper|EpicGamesLauncher|EpicWebHelper|crashpad_handler|UnityCrashHandler(32|64)?)\.exe'
    # Snapshot first, so the greps below don't see themselves.
    procs=$(ps -eo args= 2>/dev/null)
    printf '%s\n' "$procs" | grep -Ei -- "$pat" | grep -Eiv -- "$skip" | grep -v "eqs\.sh" | grep -q . && game=1
    # Feral GameMode, when a game asked for it
    [ $game = 0 ] && has gamemoded && gamemoded -s 2>/dev/null | grep -q 'is active' && game=1
}

case "$1" in
    vpnip)
        vpnip "$2" ;;
    wifiinfo)
        wifiinfo "$2" ;;
    routes)
        routes ;;
    speedtest)
        # Public speed test; $2 is the live-progress file (optional).
        if has python3; then
            exec python3 "$(dirname "$0")/speedtest.py" "$2"
        else
            printf 'ok=0\nerror=nopython\n'
        fi ;;
    wifisec)
        wifisec ;;
    wanip)
        # Our public address, as Cloudflare sees it; over IPv6 if there is no IPv4.
        wan=$(curl -fsS -m 5 https://1.1.1.1/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p')
        [ -n "$wan" ] || wan=$(curl -gfsS -m 5 'https://[2606:4700:4700::1111]/cdn-cgi/trace' 2>/dev/null | sed -n 's/^ip=//p')
        echo "wan=$wan" ;;
    state)
        state "$2" "$3" ;;
    activity)
        activity "$2" "$3" ;;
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
        if [ "$2" = on ]; then p=power-saver; else p=balanced; fi
        busctl --system set-property net.hadess.PowerProfiles /net/hadess/PowerProfiles \
            net.hadess.PowerProfiles ActiveProfile s "$p" >/dev/null 2>&1 || powerprofilesctl set "$p" ;;
    brightness)
        pct=$2
        for d in $(displays); do
            m=$(dprop "$d" MaxBrightness)
            [ -n "$m" ] || continue
            # Never 0: that turns some screens off completely.
            v=$(( (pct * m + 50) / 100 ))
            [ "$v" -ge 1 ] || v=1
            busctl --user call $SB "/org/kde/ScreenBrightness/$d" $SB.Display SetBrightness iu "$v" 1
        done ;;
    vol)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ "$2%"
        # Turning it up also unmutes, as it does through the audio module.
        if [ "$2" -gt 0 ]; then wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; fi ;;
    volfeedback)
        if command -v canberra-gtk-play >/dev/null 2>&1; then
            canberra-gtk-play -i audio-volume-change -d elevenquick >/dev/null 2>&1
        fi ;;
    mute)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    micmute)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
    run)
        # Detach from our output: a command that leaves something running in
        # the background (e.g. "... &") would otherwise keep the widget waiting.
        # Eval'd from the environment so the command is on nobody's command line.
        export EQS_CMD="${2:-$EQS_CMD}"
        sh -c 'eval "$EQS_CMD"' >/dev/null 2>&1 </dev/null ;;
    check)
        export EQS_CMD="${2:-$EQS_CMD}"
        if timeout 10 sh -c 'eval "$EQS_CMD"' >/dev/null 2>&1 </dev/null; then echo 1; else echo 0; fi ;;
    launch)
        setsid -f sh -c "$2" >/dev/null 2>&1 </dev/null ;;
    logout)
        busctl --user call org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt promptAll ;;
    usb)
        # USB drives that are plugged in: one "drive=<name>" line each.
        for d in $(usb_disks); do
            name=$(lsblk -dno LABEL "$d" 2>/dev/null | head -n1)
            [ -n "$name" ] || name=$(lsblk -no LABEL "$d" 2>/dev/null | grep -m1 .)
            [ -n "$name" ] || name=$(lsblk -dno MODEL "$d" 2>/dev/null | sed 's/ *$//')
            echo "drive=${name:-$d}"
        done ;;
    usb-eject)
        # Unmount every partition of every USB drive, then power the drive
        # off so it can be pulled out. Prints ok=<n> and fail=<name> lines.
        n=0
        for d in $(usb_disks); do
            bad=""
            for p in $(lsblk -nrpo PATH,MOUNTPOINT "$d" | awk '$2 != "" {print $1}'); do
                udisksctl unmount --no-user-interaction -b "$p" >/dev/null 2>&1 || bad=1
            done
            # An unlocked encrypted partition keeps the drive busy until locked.
            # (Fails harmlessly on one that was never unlocked.)
            for p in $(lsblk -nrpo PATH,FSTYPE "$d" | awk '$2 == "crypto_LUKS" {print $1}'); do
                udisksctl lock --no-user-interaction -b "$p" >/dev/null 2>&1
            done
            if [ -z "$bad" ] && udisksctl power-off --no-user-interaction -b "$d" >/dev/null 2>&1; then
                n=$((n + 1))
            else
                echo "fail=$(lsblk -dno MODEL "$d" 2>/dev/null | sed 's/ *$//')"
            fi
        done
        echo "ok=$n" ;;
esac
