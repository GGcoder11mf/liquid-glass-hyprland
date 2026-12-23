# source me: helpers for scripted looks at the test session
T=~/.local/share/macos-rice/test; M=$T/mt; O=${O:-/tmp/claude-1000/s/440490602292/scratchpad}; export MT_OUT=$O; A=~/.config/hypr/rices/macos/apps/build
s(){ $M ipc "$@"; }
app(){ setsid $M sh env QT_FORCE_STDERR_LOGGING=1 "$@" </dev/null >>$O/app.log 2>&1 & }
in_(){ $M in >/dev/null 2>&1; }
hy(){ $M hypr dispatch "$1" >/dev/null 2>&1; }
closeall(){ for c in $($M hypr clients | awk '/^Window /{print $2}'); do hy "hl.dsp.window.close({ window = \"address:0x$c\" })"; done; sleep .5; }
place(){ hy "hl.dsp.window.resize({ window = \"class:$1\", x = $4, y = $5 })"; hy "hl.dsp.window.move({ window = \"class:$1\", x = $2, y = $3 })"; }
png(){ magick "$@" -define png:color-type=2 $O/es.png; }
