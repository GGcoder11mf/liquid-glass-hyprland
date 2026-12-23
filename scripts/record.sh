#!/usr/bin/env bash
# Screen recording, for the capture toolbar (shell/modules/Capture.qml).
#   record.sh start FILE OUTPUT GEOMETRY|full FPS CURSOR(yes|no) SYSTEM-AUDIO(yes|no) MIC(name|none)
#   record.sh stop | pause | gif FILE
# GEOMETRY: "X,Y WxH", global. The state is a small file the shell watches, so a recording outlives a restart of the shell.
st="${MACOS_STATE:-$HOME/.local/state/macos}"; mkdir -p "$st"; S="$st/rec"          # lines: status · file · start (ms) · pid · tool
say() { printf '%s\n' "$@" > "$S"; }                       # one write, same file: the shell watches it
pid() { sed -n 4p "$S" 2>/dev/null; }
mine() { p=$(pid); [ -n "$p" ] && case "$(cat /proc/"$p"/comm 2>/dev/null)" in gpu-screen-reco*|wf-recorder) return 0 ;; esac; return 1; }
case "$1" in
start)
    file=$2 out=$3 geo=$4 fps=$5 cur=$6 sys=$7 mic=$8
    mine && exit 0
    mkdir -p "$(dirname "$file")"; log="$st/rec.log"
    aud=""; [ "$sys" = yes ] && aud=default_output; [ "$mic" != none ] && aud="${aud:+$aud|}$mic"
    run() { # tool
        if [ "$1" = gsr ]; then
            local a=(-f "$fps" -cursor "$cur" -q very_high -c mp4 -ac aac)
            if [ "$geo" = full ]; then a+=(-w "$out"); else local xy=${geo% *} wh=${geo#* }; a+=(-w region -region "$wh+${xy%,*}+${xy#*,}"); fi
            [ -n "$aud" ] && a+=(-a "$aud")
            exec gpu-screen-recorder "${a[@]}" -o "$file"
        else
            local a=(-y -r "$fps" -c libx264 -x yuv420p -p preset=veryfast -p crf=18)
            # an even size, or the encoder refuses
            if [ "$geo" = full ]; then a+=(-o "$out"); else local xy=${geo% *} wh=${geo#* }; a+=(-g "$xy $(( ${wh%x*} / 2 * 2 ))x$(( ${wh#*x} / 2 * 2 ))"); fi
            [ "$sys" = yes ] && a+=(-a"$(pactl get-default-sink 2>/dev/null).monitor")
            [ "$sys" != yes ] && [ "$mic" != none ] && a+=(-a"$([ "$mic" = default_input ] && pactl get-default-source || echo "$mic")")
            exec wf-recorder "${a[@]}" -f "$file"
        fi
    }
    # the first records on the graphics card straight from the screen; it can only see the real one
    tools=(wf); command -v gpu-screen-recorder >/dev/null && [ -z "$MACOS_TEST" ] && tools=(gsr wf)
    for t in "${tools[@]}"; do
        run $t >"$log" 2>&1 & p=$!
        sleep 0.35
        kill -0 $p 2>/dev/null || { wait $p; continue; }
        say recording "$file" "$(date +%s%3N)" $p $t
        wait $p; break
    done
    if [ -s "$file" ] && ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" >/dev/null 2>&1; then
        n=$(date +%s%3N); rm -f "$st"/thumb-*.jpg; ffmpeg -v error -y -i "$file" -frames:v 1 -vf scale=640:-2 "$st/thumb-$n.jpg" </dev/null
        say "done" "$file" "$n"
    else say failed "$file" "$(date +%s%3N)"; fi ;;
check) touch "$S" "$st/shot"; [ "$(sed -n 1p "$S")" != recording ] || mine || say idle "" "$(date +%s%3N)" ;;      # after a crash or a restart
stop)  mine && kill -INT "$(pid)" ;;
pause) mine && [ "$(sed -n 5p "$S")" = gsr ] && kill -USR2 "$(pid)" ;;
gif)   o="${2%.*}.gif"
    ffmpeg -v error -y -i "$2" -vf "fps=20,scale='min(960,iw)':-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" "$o" && printf '%s\n' "$o" "$(date +%s%3N)" > "$st/shot" ;;
esac
