# greet.sh NAME [CMD on theme]: run the login screen in the test session and photograph it
. ~/.local/share/macos-rice/test/lib.sh; O2=$O/login; cd $O
pkill -x sddm-greeter-qt; rm -rf $O2/theme; sh ~/.config/hypr/rices/macos/login/build.sh $O2/theme; ln -sfn $O2/data/theme.conf.user $O2/theme/theme.conf.user; sed -i "s#^data=.*#data=$O2/data#" $O2/theme/theme.conf
[ -n "$2" ] && (cd $O2/theme && eval "$2")
$M run env QT_FORCE_STDERR_LOGGING=1 sh -c "QT_QPA_PLATFORM=wayland sddm-greeter-qt6 --test-mode --theme $O2/theme > $O/greet.log 2>&1"; sleep 2.5; hy 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = "class:.*greeter.*" })'; sleep .8
