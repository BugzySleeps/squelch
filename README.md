# Squelch

A music remote for Linux dressed as the players you loved: scroll a click wheel, browse your library on a
little LCD, and control whatever is playing on your computer.

<p align="center"><img src="docs/screenshot.png" width="240" alt="Squelch as a black click-wheel player"></p>

- **Controls any player** through MPRIS (Spotify, browsers, mpv, …): the wheel is volume, the centre button
  scrubs, menus work like the real thing — with the click on every notch.
- **Your Spotify library** (playlists, albums, artists, liked songs) through the Spotify Web API, played on your
  Spotify Connect devices — including this computer via `spotifyd`.
- **Synced lyrics** from lrclib, a cover-flow view, a live visualiser (cava).
- **16 bodies, each with its own software:** click-wheel players (original, mini, classic, nano 1st / 3rd / 4th gen),
  HiBy R4, R8 II, R6 Pro II and Digital M500, Sony Walkman A55 KINGDOM HEARTS III, iBasso DX260 and DX320, Zune HD,
  Zune 30 and Colorfly C4 Pro. Right-click the body (or press **M**) to change model and colour; turn the player
  round to see its back.

Squelch is a fan project. It isn't affiliated with or endorsed by Apple, Microsoft, Sony, HiBy, iBasso, Colorfly or
Spotify; product names are used only to say what each look is based on.

## Run it

```sh
git clone https://github.com/BugzySleeps/squelch && cd squelch
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python -m squelch
```

Needs `playerctl`. Optional: `spotifyd` (play Spotify on this computer), `cava` (visualiser), `pw-play` (the click).

**Spotify:** create an app at <https://developer.spotify.com/dashboard> (redirect URI
`http://127.0.0.1:8898/login`), put it in `~/.config/squelch/spotify.json` as
`{"client_id": "…", "redirect_uri": "http://127.0.0.1:8898/login"}`, then sign in from Music › Sources. Playing music from Squelch needs Spotify Premium.

On Hyprland, float it and let it draw its own body:

```lua
hl.window_rule({ name = "float-squelch", match = { class = "^squelch$" }, float = true, center = true,
    border_size = 0, no_shadow = true, no_blur = true, opacity = "1.0 override 1.0 override", no_anim = true })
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

`squelch/` — Python side: players (MPRIS via playerctl), Spotify, lyrics, battery, click sound, visualiser, image cache.
`qml/` — the bodies (`Models.js` has real sizes in mm), each player's software (`Themes.js`, `Lcd`, `TouchScreen`,
`ZuneScreen`, `WalkmanScreen`, `C4Screen`…), backs (`Back.qml`). `tools/` — dev aids (`shot.sh`, `fake_player.py`).

Settings: `~/.config/squelch/squelch.conf`. Debug: `SQUELCH_OPEN=nowplaying|settings|players|music`,
`SQUELCH_SPIN=180` (show the back), `SQUELCH_TEST_EVENTS="wheel:x,y,n;click:x,y;wait:ms"`.

## Credits

Code: MIT (see `LICENSE`). Fonts: ChicagoFLF (public domain, Robin Casady), Source Sans 3, Outfit, Cinzel, Caveat (SIL OFL — licences in
`fonts/`). Lyrics: [lrclib](https://lrclib.net).
