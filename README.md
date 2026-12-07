<h1 align="center"><img src="docs/logo.svg" width="420" alt="Squelch"></h1>

<p align="center"><b>Your music, on the players you loved.</b><br>
A desktop music remote for Linux that looks, feels and <i>clicks</i> like the click-wheel players, Zunes and
hi-fi players you used to carry around — and plays your Spotify library and anything else on your computer.</p>

<p align="center">
  <a href="#sixteen-players-true-to-size">Players</a> ·
  <a href="#every-player-runs-its-own-software">Software</a> ·
  <a href="#turn-it-around">3D</a> ·
  <a href="#it-plays-everything">Music</a> ·
  <a href="#run-it">Install</a>
</p>

---

## Sixteen players, true to size

<p align="center">
  <img src="docs/lineup-1.png" alt="Six click-wheel players: original, mini, classic, nano 1st, 3rd and 4th generation">
</p>
<p align="center">
  <img src="docs/lineup-2.png" width="78%" alt="Zune 30, Zune HD, Sony Walkman A55 and Colorfly C4 Pro">
</p>
<p align="center">
  <img src="docs/lineup-3.png" alt="HiBy R4, R6 Pro II, R8 II, iBasso DX260 and DX320">
</p>

Every body is built from the real device's measurements in millimetres — the pictures above are all at the same
scale, so a nano really is that small next to a DX320. Pick from:

| Click wheel | Zune | Hi-fi players |
| --- | --- | --- |
| Original · Mini (5 colours) · Classic · Nano 1st gen · Nano 3rd gen (6 colours) · Nano 4th gen (9 colours) | Zune 30 (7 colours + Halo 3 editions) · Zune HD | HiBy R4 · R8 II · R6 Pro II · Digital M500 · Sony Walkman A55 · iBasso DX260 · DX320 · Colorfly C4 Pro |

Right-click the player (or press **M**) to switch model and colour. Make it any size with **Ctrl + wheel** — it's
drawn, not scaled, so it stays sharp.

## Every player runs its own software

<p align="center">
  <img src="docs/menus.png" width="62%" alt="Click-wheel main menu with album art beside it, and the model picker">
</p>

Squelch doesn't put one interface in different shells: each player gets the software it shipped with.

- **Click wheels** have the split-screen main menu with cover art, Cover Flow, and the period-correct look of
  each generation — the original and the mini get **monochrome LCDs**, rendered at their native resolution and
  pixelated like the real glass.
- **The Zunes** run Zune's big-type pivot interface (the Zune 30 even turns sideways).
- **HiBy, iBasso and Walkman** players get their touch-screen music apps — tap and scroll like on the real thing.
- **The Colorfly C4** gets its hi-fi VU-meter screen and hardware keys.
- The wheel **clicks on every notch**, just like it used to.

## Turn it around

<p align="center">
  <img src="docs/turntable.webp" width="230" alt="The black click-wheel player turning round to show its steel back">
</p>

The player is a real 3D object with edges and a modelled back. **Hold R and move the mouse** to turn it any way you
like; tap **R** to flip it over.

## It plays everything

- **Any player on your computer** — Spotify, your browser, mpv, … through MPRIS. The wheel is the volume, the centre
  button scrubs, the menus skip and shuffle.
- **Your whole Spotify library** — playlists, albums, artists, liked songs — browsed on the player's own screen and
  played on any of your Spotify Connect devices, including this computer via `spotifyd`.
- **Synced lyrics** that scroll with the song (from lrclib), and a live **visualiser** (cava).
- Album art is fetched once and kept on disk, so browsing stays fast.

| Key | Does |
| --- | --- |
| ↑ / ↓ or J / K | turn the wheel |
| Enter / Esc | select / back (MENU) |
| Space · N · P | play/pause · next · previous |
| R (hold + move) | turn the player in 3D |
| M | next model |
| Ctrl + wheel, Ctrl + = / − / 0 | size |

Squelch is a fan project. It isn't affiliated with or endorsed by Apple, Microsoft, Sony, HiBy, iBasso, Colorfly or
Spotify; product names are used only to say what each look is based on. The songs and covers in these screenshots are
made up.

## Run it

Squelch runs on any Linux desktop: GNOME, KDE Plasma, Cinnamon, XFCE, Hyprland, Sway and friends, Wayland or X11.
Install it with one line (for your user only, no root):

```sh
curl -fsSL https://raw.githubusercontent.com/BugzySleeps/squelch/main/install.sh | sh
```

Then open Squelch from your app menu, or run `squelch`. Run the same line again to update. To remove it:
`curl -fsSL https://raw.githubusercontent.com/BugzySleeps/squelch/main/install.sh | sh -s -- --uninstall`.

All it needs is Python 3.11 or newer, which every current distro has. If something's missing, the installer tells
you the exact command for your distro.

<details>
<summary>From source instead</summary>

```sh
git clone https://github.com/BugzySleeps/squelch ~/squelch && cd ~/squelch
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python -m squelch
```

App-menu entry: `install -Dm755 packaging/squelch-launcher.sh ~/.local/bin/squelch`, then copy
`packaging/squelch.desktop` to `~/.local/share/applications/` and `packaging/squelch.svg` to
`~/.local/share/icons/hicolor/scalable/apps/`. The launcher looks in `~/squelch`; set `SQUELCH_HOME` if you cloned it
elsewhere.
</details>

Optional extras:

- `cava`: the visualiser.
- `pw-play` (PipeWire) or `paplay` (PulseAudio): the click. One of them is almost certainly installed already.
- `spotifyd`: play Spotify on this computer. If it's installed, Squelch starts it as the device "Squelch". If you run
  it as your own service instead, set `device_name = "Squelch"` in `~/.config/spotifyd/spotifyd.conf`.

**Spotify:** create an app at <https://developer.spotify.com/dashboard> (redirect URI
`http://127.0.0.1:8898/login`), put it in `~/.config/squelch/spotify.json` as
`{"client_id": "…", "redirect_uri": "http://127.0.0.1:8898/login"}`, then sign in from Music › Sources. Playing music from Squelch needs Spotify Premium.

**Window managers:** Squelch draws its own body in a borderless window. On ordinary desktops that's all there is to
it, and on Hyprland it floats itself. On Sway or i3, float it:

```
# Sway (for i3, use class="squelch")
for_window [app_id="squelch"] floating enable, border none
```

## Extras (not in this repo)

Some looks use artwork that isn't mine to publish. Squelch reads it from `~/.local/share/squelch/extras/` if it's
there and simply leaves it out if it isn't:

| File | Used for |
| --- | --- |
| `brand.json` | `{"applePath": "<SVG path, 814×1000>", "ipodWord": "iPod"}` — logo, wordmark and small print on the click-wheel backs |
| `backs/eva-window.png`, `backs/eva-nerv.png` | HiBy R4 EVA edition back |
| `backs/miku-art.png` | HiBy M500 Hatsune Miku back |
| `backs/kh3-engraving.png` | Walkman A55 KH3 back engraving |
| `backs/c4-crest.png`, `backs/c4-crown.png` | Colorfly C4 back |
| `halo3-logo.png` | Zune 30 Halo 3 edition decal |
| `kh/sora-flight.jpg` | Walkman KH3 home screen |
| `m500/icon0-3.png`, `m500/chibi.png` | HiBy M500 app icons and sticker |

Device-specific content you own (e.g. the files from your own Halo 3 Zune) goes in `~/.local/share/squelch/halo3/`;
M500 wallpapers in `~/.local/share/squelch/m500/wallpapers/`.

## Files

`squelch/` — Python side: players (MPRIS over D-Bus), Spotify, lyrics, battery, click sound, visualiser, image cache.
`qml/` — the bodies (`Models.js` has real sizes in mm), each player's software (`Themes.js`, `Lcd`, `TouchScreen`,
`ZuneScreen`, `WalkmanScreen`, `C4Screen`…), backs (`Back.qml`). `tools/` — dev aids (`shot.sh`, `fake_player.py`).

Settings: `~/.config/squelch/squelch.conf`. Debug: `SQUELCH_OPEN=nowplaying|settings|players|music`,
`SQUELCH_SPIN=180` (show the back), `SQUELCH_TEST_EVENTS="wheel:x,y,n;click:x,y;wait:ms"`.

## Credits

Code: MIT (see `LICENSE`). Fonts: ChicagoFLF (public domain, Robin Casady), Source Sans 3, Outfit, Cinzel, Caveat, Bebas Neue (SIL OFL) and Material Symbols (Apache 2.0) — licences in
`fonts/`. Lyrics: [lrclib](https://lrclib.net).
