# macos — a macOS Tahoe-style rice for Hyprland 0.57 (Lua config) + Quickshell

[![Notes, Calendar, Clock and Calculator on the desktop](media/apps.jpg)](media/trailer.mp4)

**Trailer:** [`media/trailer.mp4`](media/trailer.mp4)

Real, refracting Liquid Glass; a Dock whose glass swells under the pointer; widgets, a Dynamic Island, a depth clock with
14 faces, a wallpaper that follows the time of day; and its own apps, from a file browser to a web browser.

> Not affiliated with Apple. The apps, their icons and the wallpapers are original; the WhiteSur icons and cursors come from
> [vinceliuice](https://github.com/vinceliuice) and are not included.

## Install
Made for Arch with **Hyprland 0.57** (Lua config) and one 1080p screen; other setups may need changes.

1. Packages: `quickshell-git ttf-material-symbols-variable inter-font hyprlock hypridle cliphist wl-clipboard grim slurp hyprpicker
   libqalculate fd ripgrep ffmpeg imagemagick libarchive 7zip libsecret`, and for the apps `cmake ninja qt6-declarative qt6-webengine
   qt6-multimedia qt6-svg syntax-highlighting`. Icons and cursors: WhiteSur.
2. `git clone <this repo> ~/.config/hypr/rices/macos` (the path matters).
3. Load it from `~/.config/hypr/hyprland.lua`: `dofile(os.getenv("HOME") .. "/.config/hypr/rices/macos/init.lua")`, or use the
   switcher in `tools/rice` if you keep several rices.
4. Titlebars: clone [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins) to `~/.local/src/hyprland-plugins`, then run
   `scripts/plugins.sh build` inside Hyprland.
5. The apps: `apps/install.sh` (installs for your user only). Quick Actions also use `tesseract tesseract-data-eng poppler`.
6. Depth wallpapers and Remove Background: `scripts/models.sh` (downloads two models, about 280 MB, once).
7. The login (SDDM with Qt 6): `sudo sh login/install.sh`. SDDM then starts the desktop by itself, **locked from its first frame**, and
   our lock screen is the login screen: by the time you type your password everything behind it is loaded, so there is no black gap.
   `--plain` only installs the matching SDDM theme (asks first, loads after); `--undo` goes back.

Switch: `rice macos` (this session) · `rice default macos` (at login) · back: `rice maximal`.

## Liquid glass, for real
Every glass surface is refracted by the **compositor**, not painted on:
- `decoration.blur.variant = 8` (acrylic), with our own lens shader `shaders/hypr/acrylicfinish.frag`
  (loaded by `start.sh` via `hyprctl reloadshaders`; `rice` restores Hyprland's own when you switch away):
  a convex squircle bezel (~21 % of the short side, after kube.io / liquidGL) refracts by Snell's law (n = 1.5),
  magnifying at the rim and flat in the middle; dispersion on the bezel only; a crisp specular rim lit from the
  top-left and through the glass; light frost (blur 3 × 2) and **adaptive** legibility — frosted panels darken
  bright backdrops in dark mode / lift dark ones in light mode, keeping their hue (the shell sets the acrylic tint
  per appearance so the shader knows which).
- `plugins/liquidglass` (our plugin) gives each shell surface a real **rounded** lens (Hyprland only rounds windows) and its own clarity, read from the layer namespace:
  `macos-glass-dock:f40:clear` = 40 % corner radius, clear glass; `…:r12:panel` = 12 px radius, frosted panel; `…:pill`; `…:c35` (fixed clarity).
  `:in` = the lens is the bounding box of the surface's **input region** (the Dock draws glass and icons on one
  surface and moves the glass with its input region: no per-frame surface resizes, glass and icons never drift).
  Live values: `plugin:liquidglass:clear_clarity`, `plugin:liquidglass:panel_clarity`; windows use `decoration:blur:acrylic:clarity`.

  `:px` = the lens is written into the picture itself: `shell/widgets/GlassHost.qml` keeps menus, panels, Spotlight and the shelf on one
  screen-sized surface, so glass, text and shadow are always the same frame (moving a layer surface shows its new box before its new
  picture: that was the white flicker when sweeping over the menus).

## Behaviour notes
- The active window is always frontmost (`windows.lua` raises floating windows on every focus change except hover focus);
  new windows cascade instead of opening exactly on top of each other; focusing never warps the pointer.
- ⌘Tab: Hyprland itself watches for ⌘ being released (`hl.is_key_down`), so the switcher never grabs the keyboard;
  a quick tap goes straight to the previous app, holding shows the shelf (Tab/⇧Tab/←/→, Q quit, H hide, ⎋ cancel).
- Drag a window to a side, corner or the top of the screen: a pane of glass shows where it will go. After a half, the other windows
  line up in the free half to pick from. Dragging a tiled window away gives it its old size back.
- Stage Manager (Window or View menu, Control Centre, Settings): one app in the middle, the others wait at the left edge as tilted pictures. Shift-click one to put it beside
- Stacks: folders beside the Trash open as a fan or a pane of glass. Right-click a folder in Files > Add to Dock. Files can be dropped on Dock folders, apps and the Trash
- Desktop files: `~/Desktop` lies on the wallpaper; lasso, rename, drag. Right-click the desktop > Use Stacks piles them by kind
- A grey dot under a Dock icon: no window, but still running (tray or music)
- Shelf: shake a file, picture or text you are dragging, or hold it at the top of the screen; drop it there and drag it out again
  later, anywhere. It only remembers where things are (nothing is moved) and forgets them when you log out.
- Dynamic Island: shows one activity, a second one drips off as a bubble (scroll or click to swap). Anything can report progress:
  `qs -p ~/.config/hypr/rices/macos/shell ipc call shell progress ID ICON TITLE 0.4 "3 min left"` (1 = done). Cove and Ripple do.
- The pointer is one shape that flows into the next (arrow → resize handle → text → hand): distance-field morph in
  `plugins/liquidglass/cursor.hpp`. Off with Reduce Motion.
- Windows resize from every edge and corner, a few pixels inside as well as outside (`plugins/liquidglass/edges.hpp`). The green
  button zooms: the window fills the space but stays an ordinary window (`MAC.zoom`).
- Open and Save panels of other apps are ours too (Files, `apps/cove/portal.h`): GTK and Firefox/Chromium/Electron apps after the
  next login; Qt apps keep their own dialog.
- Windows grow out of their Dock (or Launchpad) icon and the last one shrinks back into it; dialogs and second windows
  zoom in place (`plugins/liquidglass`, part 5; timing in `look.lua`). Apps that blank their window before closing
  still fly with their last picture.
- The glass clock bends only what is behind it: the cut-out subject is removed first (`shaders/behind.frag`).
- Folders and the Trash open in Cove (`scripts/files.sh`; Dolphin if Cove isn't installed).
- Screenshots (⇧⌘3/4, Print) all land in `~/Pictures/Screenshots` (⌃ variants also copy).
- **⇧⌘5** opens the capture toolbar: screen, window or area, as a picture or a recording (system audio, microphone, timer, click rings, pointer). ⌃⌘Esc or the time in the menu bar stops it. The thumbnail in the corner can be dragged out, marked up, swiped away or turned into a GIF. Recording needs `gpu-screen-recorder` (or `wf-recorder`).
- Appearance: one slider from clear to tinted glass, and app icons in four looks (default, dark, clear, tinted) for every app (`shell/shaders/appicon.frag`).
- Menu Bar: twelve items to switch on and drag into order (`shell/services/BarItems.qml`); menus with or without icons.
- Files: right-click a folder › Customize Folder for a colour and a symbol or emoji, kept in the folder itself (`user.rice.folder`).
- Every app reopens at the size it was closed with, also after a restart (`plugins/liquidglass/sizes.hpp`, stored in `~/.local/state/macos/window-sizes`).
- A window that overlaps no other gets the focus when the pointer rests on it (Desktop & Dock).
- Tune everything in **System Settings › Appearance › Liquid Glass**.

## What's here
Menu bar (app menus, status items, tray, clock) · Dock (magnification, bounce, minimised windows, context menus) ·
Control Center (36 controls: "Edit Controls" adds, removes, moves and resizes them) · Notification Center (+ calendar, weather) · banners · volume panel that flows out of the menu bar symbol · Spotlight (apps, calculator,
files, actions with quick keys, the menus of the app in front, clipboard history, web) · Launchpad (groups, most used apps, one tile shape for every icon) · Mission Control (live thumbnails, Spaces bar, drag to desktop) · ⌘Tab
switcher · alerts (Shut Down / Restart / Log Out / Empty Trash) · System Settings (every option, live) ·
About This Computer · Hot Corners · traffic-light titlebars (hyprbars) · own lock screen (hyprlock as fallback) · idle (hypridle).

## Clocks
14 faces (numerals, tall, digital), shared by the desktop, the lock screen and the login screen. Drag the clock on the desktop to
move it, double-click it to resize it; System Settings › Clock has style, colour, font, weight, seconds and date. On *Automatic* the
clock finds a place behind the scenery by itself. Faces live in `shell/clock/Face.qml`, the catalogue in `shell/services/Clocks.qml`.

Any picture can be a depth wallpaper: `scripts/depth.py` works out how near everything is and what the subject is (about 4 s, on this
computer, then the models are unloaded). Start it from Wallpaper settings, Cove, Preview or a picture in Ripple.

## Apps
Native Qt 6 apps in `apps/`, drawn with one shared toolkit (`apps/kit`) that follows the desktop's appearance, accent colour and
glass live. In-app shortcuts use ⌃ (Super belongs to the desktop).

| App | What it does |
|---|---|
| **Cove** (`rice-cove`) | File browser, shown as "Files": icons, list, columns and gallery; preview panel (⇧⌃P); tabs, split view, Quick Look, tags, search, batch rename, archives, Trash, undo for everything; Quick Actions (convert, rotate, remove background, text from pictures, PDF, MP3, GIF), what takes up space. Stays loaded, so windows open at once |
| **Ripple** (`rice-ripple`) | Web browser (Chromium engine): glass toolbar, top or side tabs, tab overview, ad and tracker blocking (EasyList), reader, private windows, floating video, bookmarks, history, downloads, passwords in the system keyring, import, userscripts, split view (⇧⌃E), command palette (⌃K), hiding parts of a page, depth wallpaper maker |
| Calculator, Calendar, Clock, Notes, Text Editor, Preview, Player, Voice Memos, Activity Monitor, Weather, Passwords | `rice-suite <app>` |
| **Time Machine** | Hourly backups of the home folder to another disk, or to its own (sharing space on btrfs) (`scripts/backup.py`: plain files named by their SHA-256, readable without this program), and a window to go back in time; test with `scripts/backup-test.py [FOLDER]` |
| **Shortcuts** | Chains of about 65 actions with If, Repeat and variables, run from the app, the menu bar, Spotlight or a file's Quick Actions, or by themselves (time, login, lock, apps, network, Bluetooth, folders, disks, Focus, full screen). Engine `scripts/shortcuts.py`, test `scripts/shortcuts-test.py` |
| **Screen Time, on-screen keyboard** | Settings › Screen Time; the keyboard with Win + Alt + F5 (`rice-keys`) |

Google refuses to sign people in from browsers built on this engine; when it does, Ripple says so and offers to continue in Firefox.

Limits: Ripple can't play DRM video (Netflix, Spotify's web player), gets engine security fixes when your distribution updates
`qt6-webengine`, and runs only the page scripts of Chrome extensions.

Tests: `ninja -C apps/build rice-cove-test rice-ripple-test`, then run both programs.

## Credits
`shaders/hypr/acrylicfinish.frag` is based on Hyprland's own shader (BSD 3-Clause, © the Hyprland developers; text in
`shaders/hypr/LICENSE.hyprland`). The Wayland protocol headers in `tools/test` carry their own licences.

## Files
- `init.lua` → `env look input rules windows liquidglass titlebars keybinds autostart`
- `shell/` Quickshell config: `services/` (state: Prefs, HyprSync…), `modules/` (UI), `widgets/`, `settings/` (panes)
- `scripts/start.sh` (start / `start.sh shell`), `scripts/screenshot.sh`, `scripts/plugins.sh` (rebuild plugins)
- Prefs: `~/.local/state/macos/prefs.json`. Generated: `generated/` (hypridle.conf, hyprlock vars).

## After a Hyprland update
`scripts/plugins.sh build` rebuilds both plugins against the new version (start.sh also checks this). If a plugin
can't load, the rice still works: square-cornered lens and no titlebars until it is rebuilt.

## Keys (⌘ = Super)
⌘Space Spotlight (⌃1–4: apps, files, actions, clipboard) · ⌘V clipboard history · ⇧⌘N quick note · ⇧⌘O copy text from the screen · ⌘A Launchpad · ⌘↑ Mission Control · ⌘Tab apps · ⌘C Control Center · ⌘N Notifications ·
⌘, Settings · ⌘/ all shortcuts · ⌘Q or ⌘W close the window · ⌥⌘Q quit the app (all its windows) · ⌘M minimise · ⌘H hide · ⇧⌘3/4/5 screenshots · ⌥⌘1–9 move window to a desktop · ⌃⌘Q lock.

## Lock screen, wallpaper, widgets
- Lock screen: `shell/modules/LockScreen.qml`, started by `scripts/lock.sh`. `scripts/lock-guard.sh` starts hyprlock if the shell crashes or hangs while locked. Prefer hyprlock: `qs -p ~/.config/hypr/rices/macos/shell ipc call shell set lockEngine hyprlock`.
- Wallpaper kinds: Glass Hills (follows the time), pictures, folders of pictures named by hour, `.heic`, video. Subjects are cut out locally by `scripts/depth.py` (model in `~/.local/share/macos-rice`).
- Login screen: `login/build.sh` makes an SDDM theme from the shell's own files. The shell leaves the current wallpaper, clock settings and your picture in `/var/lib/liquid-glass-login` (`shell/services/Login.qml`); a plain login appears if the glass one can't load.
- Minimising: `shell/modules/GenieLayer.qml` pours the window into the Dock; `MAC.minimize` parks it plainly if the shell doesn't answer.
- Widgets: right-click the desktop › Edit Widgets…. Timers: type `timer 5m tea` in Spotlight.

### Widgets from apps
The gallery's **Apps** tab lists `shell/data/widgets/*.json` and `~/.local/share/rice/widgets/*.json` (yours win if the names match). One file per widget:

```json
{ "name": "Uptime", "icon": "timer", "color": "#34c759", "sizes": ["s", "m"], "every": 60,
  "run": ["python3", "{here}/uptime.py"], "open": ["foot", "btop"] }
```
`icon` is a Material Symbol, `every` is in seconds, `{here}` is the file's folder; `MACOS_WIDGET_SIZE` (s, m, l) is set. Plain text from the command is shown as it is.
JSON can have `title`, `big`, `sub`, `text`, `value` (0…1, a gauge), `line` (numbers, a curve) and `rows`: `[{ "icon", "title", "note", "value", "open", "dim" }]`.
`open` is a file, an address or a command list. A widget runs with your rights, so only add ones you trust. It pauses in full screen and while locked.

## Testing changes safely
`tools/test/mt start` (copy the folder to `~/.local/share/macos-rice/test` first and compile `input.c`) runs this rice in a hidden nested Hyprland with its own D-Bus and state, so the real
desktop is never touched. `mt restart [SHELLDIR]`, `mt shot NAME`, `mt ipc …`, `mt hypr …`, `mt in` (pointer/keyboard script on
stdin, see `input.c`), `mt errs`, `mt stop`.

## Performance notes
- Dock icons are plain `Image`s drawn once at full magnification and scaled by the GPU. `IconImage` re-renders the SVG at every
  size (Dock fell to ~20 fps under the pointer).
- Launchpad's grid is built 2.5 s after start with `asynchronous` icons; built at start it cost ~5 s before the desktop answered.
- Layer surfaces keep a pointer drag only while something has keyboard focus, hence `OnDemand` on the Dock and widgets when no
  window is active.
