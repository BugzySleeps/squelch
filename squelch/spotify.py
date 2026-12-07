"""Spotify for Squelch: your library through the Web API, played on your own Spotify devices
(Spotify Connect: the phone, the desktop app...). Squelch plays no audio itself.

Sign-in is PKCE with your own Spotify developer app (its Client ID + redirect URI live in
~/.config/squelch/spotify.json, seeded from Pollen's config if there is one).
Tokens: ~/.local/share/squelch/spotify-token.json (0600). Library cache: ~/.cache/squelch/spotify-library.json.

Web API notes (2026): /me/tracks, /me/albums, /me/playlists, /me/following still work;
playlist contents (GET /playlists/{id}/items) only for playlists you own or collaborate on,
so followed playlists can be played as a whole but not listed.
"""

import base64
import hashlib
import http.client
import json
import os
import secrets
import shutil
import subprocess
import threading
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

from PySide6.QtCore import Property, QObject, QUrl, Signal, Slot
from PySide6.QtGui import QDesktopServices

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "squelch" / "spotify.json"
TOKEN = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share")) / "squelch" / "spotify-token.json"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "squelch" / "spotify-library.json"
POLLEN = HOME / ".config/pollen/config.toml"
SPOTIFYD = shutil.which("spotifyd") or str(HOME / ".local/bin/spotifyd")   # this computer as the device "Squelch"
DEVICE = "Squelch"

API = "https://api.spotify.com/v1"
SCOPES = ("user-library-read playlist-read-private playlist-read-collaborative user-follow-read "
          "user-read-private user-read-playback-state user-modify-playback-state "
          "playlist-modify-private playlist-modify-public")


class ApiError(Exception):
    def __init__(self, status, reason):
        super().__init__(f"{status} {reason}")
        self.status, self.reason = status, reason


def _write_private(path: Path, data: dict):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.touch(mode=0o600)
    tmp.write_text(json.dumps(data, indent=1))
    tmp.replace(path)


def _load(path: Path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return None


def _image(images):
    """A ~300 px cover from a Spotify images list."""
    if not images:
        return ""
    best = min(images, key=lambda i: abs((i.get("width") or 300) - 300))
    return best.get("url", "")


def _track(t, album=None):
    album = album or t.get("album") or {}
    return {
        "uri": t.get("uri", ""),
        "name": t.get("name", ""),
        "artist": ", ".join(a.get("name", "") for a in t.get("artists", [])),
        "album": album.get("name", ""),
        "art": _image(album.get("images")),
        "length": (t.get("duration_ms") or 0) / 1000,
    }


class Spotify(QObject):
    changed = Signal()                 # sign-in state, sync state, messages
    libraryChanged = Signal()
    tracksReady = Signal(str)          # "playlist:<id>" finished loading
    notice = Signal(str)               # something the user should see (e.g. why a song didn't play)
    expecting = Signal("QVariant")     # the song we just asked for (title/artist/art) for Now Playing
    _post = Signal(object)             # run a function on the Qt thread

    def __init__(self, parent=None):
        super().__init__(parent)
        self._post.connect(lambda fn: fn())
        self._cfg = self._config()
        self._tok = _load(TOKEN) or {}
        self._lib = _load(CACHE) or {}
        self._playlist_tracks = {}     # id -> [track] (owned playlists, loaded on demand)
        self._status = ""
        self._syncing = False
        self._server = None
        self._lock = threading.Lock()
        self._conns = []                 # kept-alive HTTPS connections to the Web API
        if self.signedIn:
            self.sync()

    # ---------- config / state ----------
    def _config(self):
        cfg = _load(CONFIG)
        if cfg and cfg.get("client_id"):
            return cfg
        # first run: borrow the Spotify app made for Pollen (same owner, redirect already registered)
        try:
            sp = tomllib.loads(POLLEN.read_text()).get("spotify", {})
            if sp.get("client_id"):
                cfg = {"client_id": sp["client_id"],
                       "redirect_uri": sp.get("redirect_uri", "http://127.0.0.1:8898/login")}
                _write_private(CONFIG, cfg)
                return cfg
        except (OSError, tomllib.TOMLDecodeError):
            pass
        return {}

    def _set(self, status=None, syncing=None):
        if status is not None:
            self._status = status
        if syncing is not None:
            self._syncing = syncing
        self.changed.emit()

    def _later(self, fn):
        """Run fn on the Qt thread (safe from worker threads)."""
        self._post.emit(fn)

    def _bg(self, fn):
        threading.Thread(target=fn, daemon=True).start()

    @Property(bool, notify=changed)
    def configured(self):
        return bool(self._cfg.get("client_id"))

    @Property(bool, notify=changed)
    def signedIn(self):
        return bool(self._tok.get("refresh_token"))

    @Property(bool, notify=changed)
    def needsReauth(self):
        """Signed in, but before Squelch asked for permissions it needs now (e.g. editing playlists)."""
        if not self.signedIn:
            return False
        have = set(self._tok.get("scope", "").split())
        return not set(SCOPES.split()) <= have

    @Property(bool, notify=changed)
    def syncing(self):
        return self._syncing

    @Property(str, notify=changed)
    def status(self):
        return self._status

    @Property(str, notify=changed)
    def user(self):
        return self._lib.get("user", {}).get("name", "") or self._tok.get("user", "")

    # ---------- sign-in (PKCE) ----------
    @Slot()
    def login(self):
        if not self.configured:
            self._set("No Spotify app set up")
            return
        verifier = secrets.token_urlsafe(64)[:96]
        challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
        state = secrets.token_urlsafe(16)
        redirect = self._cfg["redirect_uri"]
        url = "https://accounts.spotify.com/authorize?" + urllib.parse.urlencode({
            "client_id": self._cfg["client_id"], "response_type": "code", "redirect_uri": redirect,
            "code_challenge_method": "S256", "code_challenge": challenge, "state": state, "scope": SCOPES,
        })
        parsed = urllib.parse.urlparse(redirect)
        me = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *a):
                pass

            def do_GET(self):
                q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
                ok = q.get("state", [""])[0] == state and "code" in q
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.end_headers()
                msg = "Signed in. You can close this tab and go back to Squelch." if ok else "Sign-in didn't work. Try again from Squelch."
                self.wfile.write(f"<html><body style='font:20px sans-serif;margin:60px'>{msg}</body></html>".encode())
                if ok:
                    code = q["code"][0]
                    me._bg(lambda: me._exchange(code, verifier, redirect))
                else:
                    me._later(lambda: me._set("Sign-in cancelled"))
                threading.Thread(target=self.server.shutdown, daemon=True).start()

        self._stop_server()
        try:
            self._server = HTTPServer((parsed.hostname, parsed.port), Handler)
        except OSError as e:
            self._set(f"Port {parsed.port} is busy ({e.strerror})")
            return
        threading.Thread(target=self._server.serve_forever, daemon=True).start()
        self._set("Finish signing in in your browser")
        QDesktopServices.openUrl(QUrl(url))

    def _stop_server(self):
        if self._server:
            threading.Thread(target=self._server.shutdown, daemon=True).start()
            self._server = None

    def _token_request(self, form):
        req = urllib.request.Request("https://accounts.spotify.com/api/token",
                                     data=urllib.parse.urlencode(form).encode(),
                                     headers={"Content-Type": "application/x-www-form-urlencoded"})
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.loads(r.read())

    def _exchange(self, code, verifier, redirect):
        try:
            t = self._token_request({"grant_type": "authorization_code", "code": code, "redirect_uri": redirect,
                                     "client_id": self._cfg["client_id"], "code_verifier": verifier})
        except (urllib.error.URLError, ValueError) as e:
            self._later(lambda: self._set(f"Sign-in failed: {e}"))
            return
        self._store_token(t)
        self._later(lambda: (self._set("Signed in"), self.sync()))

    def _store_token(self, t):
        with self._lock:
            self._tok.update({
                "access_token": t["access_token"],
                "refresh_token": t.get("refresh_token", self._tok.get("refresh_token")),
                "expires_at": time.time() + t.get("expires_in", 3600) - 60,
                "scope": t.get("scope", ""),
            })
            _write_private(TOKEN, self._tok)

    def _access(self):
        with self._lock:
            fresh = self._tok.get("access_token") and time.time() < self._tok.get("expires_at", 0)
        if fresh:
            return self._tok["access_token"]
        t = self._token_request({"grant_type": "refresh_token", "refresh_token": self._tok["refresh_token"],
                                 "client_id": self._cfg["client_id"]})
        self._store_token(t)
        return self._tok["access_token"]

    @Slot()
    def logout(self):
        self._tok = {}
        self._lib = {}
        self._playlist_tracks = {}
        for p in (TOKEN, CACHE):
            p.unlink(missing_ok=True)
        self._set("Signed out")
        self.libraryChanged.emit()

    # ---------- Web API ----------
    def _request(self, method, path, data, headers):
        """One request over a kept-alive HTTPS connection (a small pool): no DNS + connect + TLS
        handshake per call. On a laggy connection that handshake was most of each call's 2-6 s."""
        for attempt in (0, 1):
            with self._lock:
                conn = self._conns.pop() if self._conns else None
            fresh = conn is None
            if fresh:
                conn = http.client.HTTPSConnection("api.spotify.com", timeout=15)
            try:
                conn.request(method, path, body=data, headers=headers)
                r = conn.getresponse()
                raw = r.read()
            except (http.client.HTTPException, OSError):
                conn.close()
                if fresh or attempt:
                    raise
                continue                                # a kept connection had gone stale: once more, fresh
            with self._lock:
                self._conns.append(conn)
            return r.status, r.headers, raw

    def _api(self, method, path, params=None, body=None):
        if path.startswith("http"):                     # paging hands back full URLs
            path = urllib.parse.urlparse(path)
            path = path.path + ("?" + path.query if path.query else "")
        else:
            path = "/v1" + path
        if params:
            path += ("&" if "?" in path else "?") + urllib.parse.urlencode(params)
        data = json.dumps(body).encode() if body is not None else (b"" if method in ("PUT", "POST") else None)
        for _ in range(4):
            status, headers, raw = self._request(method, path, data, {
                "Authorization": "Bearer " + self._access(), "Content-Type": "application/json"})
            if status == 429:                           # rate limited: wait as told
                time.sleep(min(30, int(headers.get("Retry-After", "2"))))
                continue
            if status in (500, 502, 503, 504) and method == "GET":   # a gateway hiccup: lookups just retry
                time.sleep(1)
                continue
            if status >= 400:
                reason = ""
                try:
                    err = json.loads(raw).get("error", {})
                    reason = err.get("reason") or err.get("message", "") if isinstance(err, dict) else str(err)
                except ValueError:
                    pass
                raise ApiError(status, reason)
            try:
                return json.loads(raw) if raw.strip() else {}
            except ValueError:
                return {}       # player endpoints sometimes answer 200 with a non-JSON body: still a success
        raise ApiError(429, "rate limited")

    def _pages(self, path, params, key=None):
        """Every item of a paged endpoint (offset paging or cursor paging)."""
        out, url, first = [], path, True
        while url:
            data = self._api("GET", url, params if first else None)
            first = False
            if key:
                data = data.get(key, {})
            out += data.get("items", [])
            url = data.get("next")
        return out

    # ---------- library sync ----------
    @Slot()
    def sync(self):
        if not self.signedIn or self._syncing:
            return
        self._set("Syncing library…", syncing=True)
        self._bg(self._sync)
        self._bg(self._heal_quiet)          # and fix a stuck spotifyd before anyone presses play

    def _heal_quiet(self):
        try:
            self._heal_spotifyd()
        except Exception:
            pass

    def _sync(self):
        try:
            me = self._api("GET", "/me")
            playlists = [{
                "id": p["id"], "uri": p["uri"], "name": p.get("name", ""),
                "art": _image(p.get("images")),
                "owned": p.get("owner", {}).get("id") == me.get("id") or bool(p.get("collaborative")),
            } for p in self._pages("/me/playlists", {"limit": 50}) if p]
            albums = []
            for it in self._pages("/me/albums", {"limit": 50}):
                a = it.get("album") or {}
                tracks = [_track(t, a) for t in (a.get("tracks") or {}).get("items", [])]
                albums.append({"id": a.get("id", ""), "uri": a.get("uri", ""), "name": a.get("name", ""),
                               "artist": ", ".join(x.get("name", "") for x in a.get("artists", [])),
                               "art": _image(a.get("images")), "tracks": tracks})
            songs = [_track(it["track"]) for it in self._pages("/me/tracks", {"limit": 50}) if it.get("track")]
            followed = [a.get("name", "") for a in
                        self._pages("/me/following", {"type": "artist", "limit": 50}, key="artists")]
        except ApiError as e:
            msg = "Spotify said no (" + (e.reason or str(e.status)) + ")"
            self._later(lambda: self._set(msg, syncing=False))
            return
        except (urllib.error.URLError, OSError, http.client.HTTPException, ValueError) as e:
            self._later(lambda: self._set(f"Couldn't reach Spotify ({e})", syncing=False))
            return
        lib = {"user": {"id": me.get("id", ""), "name": me.get("display_name") or me.get("id", ""),
                        "product": me.get("product", "")},
               "playlists": playlists, "albums": albums, "songs": songs, "followed": followed,
               "synced": time.time()}
        _write_private(CACHE, lib)

        def done():
            self._lib = lib
            self._playlist_tracks = {}
            self._set(f"{len(songs)} songs · {len(albums)} albums · {len(playlists)} playlists", syncing=False)
            self.libraryChanged.emit()
        self._later(done)

    # ---------- library for the screens ----------
    @Slot(result=list)
    def playlists(self):
        return self._lib.get("playlists", [])

    @Slot(result=list)
    def albums(self):
        return sorted(({k: v for k, v in a.items() if k != "tracks"} for a in self._lib.get("albums", [])),
                      key=lambda a: a["name"].lower())

    @Slot(str, result=list)
    def albumTracks(self, album_id):
        return next((a["tracks"] for a in self._lib.get("albums", []) if a["id"] == album_id), [])

    @Slot(result=list)
    def songs(self):
        return sorted(self._lib.get("songs", []), key=lambda t: t["name"].lower())

    def _all_tracks(self):
        seen, out = set(), []
        for t in self._lib.get("songs", []) + [t for a in self._lib.get("albums", []) for t in a["tracks"]]:
            if t["uri"] not in seen:
                seen.add(t["uri"])
                out.append(t)
        return out

    @Slot(result=list)
    def artists(self):
        names = set(self._lib.get("followed", []))
        for t in self._all_tracks():
            names.add(t["artist"].split(", ")[0])
        return sorted((n for n in names if n), key=str.lower)

    @Slot(str, result=list)
    def artistAlbums(self, name):
        return [a for a in self.albums() if name in a["artist"].split(", ")]

    @Slot(str, result=list)
    def artistSongs(self, name):
        return sorted((t for t in self._all_tracks() if name in t["artist"].split(", ")),
                      key=lambda t: t["name"].lower())

    @Slot(str, result="QVariant")
    def playlistTracks(self, playlist_id):
        """The tracks if loaded; otherwise starts loading (tracksReady fires) and returns None."""
        if playlist_id in self._playlist_tracks:
            return self._playlist_tracks[playlist_id]
        self._playlist_tracks[playlist_id] = None

        def load():
            try:
                items = self._pages(f"/playlists/{playlist_id}/items", {"limit": 100})
                tracks = [_track(it.get("item") or it.get("track")) for it in items
                          if (it.get("item") or it.get("track") or {}).get("type", "track") == "track"
                          and (it.get("item") or it.get("track"))]
            except (ApiError, urllib.error.URLError, OSError, http.client.HTTPException, ValueError):
                tracks = []

            def done():
                self._playlist_tracks[playlist_id] = tracks
                self.tracksReady.emit("playlist:" + playlist_id)
            self._later(done)
        self._bg(load)
        return None

    # ---------- playback (on your Spotify devices) ----------
    # ---------- starting playback ----------
    # Two things made playing slow and flaky on a shaky connection:
    #  - with spotifyd idle, a play took three trips (play -> 404 "no active device" -> list devices -> play);
    #    when spotifyd is the player in use we now send it straight there in one trip.
    #  - Spotify's gateway answers 502/503/504 when its relay to spotifyd is slow, even though the song
    #    often DID start ("Bad gateway" with music playing). Now we check what's playing before complaining,
    #    and only if it really didn't start: restart spotifyd and try once more.
    TRANSIENT = (500, 502, 503, 504)

    def _spotifyd_in_use(self):
        """spotifyd shows up on MPRIS once it has played something: then it's the device to use."""
        try:
            out = subprocess.run(["playerctl", "-l"], capture_output=True, text=True, timeout=2).stdout
        except (OSError, subprocess.SubprocessError):
            return False
        return any(line.startswith("spotifyd") for line in out.split())

    def _squelch_device_id(self, refresh=False):
        if refresh or not getattr(self, "_squelch_id", None):
            self._squelch_id = next((d["id"] for d in self._devices() if d.get("name") == DEVICE), None)
        return self._squelch_id

    @staticmethod
    def _wanted_uri(body):
        off = body.get("offset") or {}
        if "uri" in off:
            return off["uri"]
        if "uris" in body and "position" in off:
            return body["uris"][off["position"]]
        return None

    def _started(self, body, tries=4):
        """Did the play actually take? (after a gateway error)"""
        want = self._wanted_uri(body)
        for _ in range(tries):
            time.sleep(0.8)
            try:
                st = self._api("GET", "/me/player") or {}
            except (ApiError, OSError, http.client.HTTPException, ValueError):
                continue
            item = (st.get("item") or {}).get("uri")
            if st.get("is_playing") and (want is None or item == want):
                return True
        return False

    def _play(self, body, shuffle=None):
        def set_shuffle(dev_id=None):
            if shuffle is not None:          # after the song has started, so it doesn't wait on this
                params = {"state": "true" if shuffle else "false"}
                if dev_id:
                    params["device_id"] = dev_id
                self._bg(lambda: self._quiet("PUT", "/me/player/shuffle", params))

        def play_on(dev_id):
            self._api("PUT", "/me/player/play", {"device_id": dev_id} if dev_id else None, body)
            set_shuffle(dev_id)

        def run():
            try:
                dev = self._squelch_device_id() if self._spotifyd_in_use() else None
                try:
                    play_on(dev)
                except ApiError as e:
                    if e.status in self.TRANSIENT:
                        if self._started(body):
                            set_shuffle(dev)
                            return
                        # it really didn't start: spotifyd's link to Spotify is stuck - restart it, try again
                        self._heal_spotifyd(force=True)
                        play_on(self._squelch_device_id(refresh=True))
                    elif e.status == 404:
                        # nothing active, or our cached id is stale: pick a device (starting spotifyd if needed)
                        picked = self._pick_device()
                        if not picked:
                            raise ApiError(404, "NO_DEVICE")
                        play_on(picked["id"])
                    else:
                        raise
            except ApiError as e:
                if e.status in self.TRANSIENT and self._started(body, tries=2):
                    return
                why = {"PREMIUM_REQUIRED": "Playing from Squelch needs Spotify Premium.",
                       "NO_DEVICE": "No Spotify device is online. Open Spotify on your phone, or check that spotifyd is running."
                       }.get(e.reason, f"Spotify couldn't play that ({e.reason or e.status}). Try again in a moment."
                             if e.status in self.TRANSIENT else f"Spotify couldn't play that ({e.reason or e.status}).")
                self._later(lambda: self.notice.emit(why))
            except (urllib.error.URLError, OSError, http.client.HTTPException, ValueError) as e:
                msg = f"Couldn't reach Spotify ({e})"
                self._later(lambda: self.notice.emit(msg))
        self._bg(run)

    def _quiet(self, method, path, params=None, body=None):
        try:
            self._api(method, path, params, body)
        except (ApiError, OSError, http.client.HTTPException, ValueError):
            pass

    def _expect(self, track_uri):
        """Tell Now Playing what's coming before the player reports it."""
        t = next((t for t in self._all_tracks() + [x for v in self._playlist_tracks.values() if v for x in v]
                  if t["uri"] == track_uri), None)
        if t:
            self.expecting.emit(t)

    def _devices(self):
        return self._api("GET", "/me/player/devices").get("devices", [])

    def _heal_spotifyd(self, found=None, force=False):
        """Make sure this computer's spotifyd shows up as the "Squelch" device. If it isn't running, start it; if it
        IS running but missing (its connection to Spotify dropped - "Websocket peer does not respond" on flaky
        Wi-Fi - and it never came back), restart it. Waits up to ~15 s for it to appear. Returns the devices."""
        found = self._devices() if found is None else found
        if not os.path.exists(SPOTIFYD) or (not force and any(d.get("name") == DEVICE for d in found)):
            return found
        try:
            has_unit = subprocess.run(["systemctl", "--user", "cat", "spotifyd.service"],
                                      capture_output=True).returncode == 0
        except OSError:                                 # no systemd
            has_unit = False
        if has_unit:
            running = subprocess.run(["systemctl", "--user", "is-active", "--quiet", "spotifyd.service"]).returncode == 0
            subprocess.run(["systemctl", "--user", "restart" if running else "start", "spotifyd.service"],
                           capture_output=True)
        else:
            subprocess.run(["pkill", "-x", "spotifyd"], capture_output=True)
            subprocess.Popen([SPOTIFYD, "--device-name", DEVICE], stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
        if force:
            time.sleep(2)                          # let the old session drop off the list first
        for _ in range(15):                       # it takes a few seconds to sign in and appear
            time.sleep(1)
            found = self._devices()
            if any(d.get("name") == DEVICE for d in found):
                break
        self._squelch_id = next((d["id"] for d in found if d.get("name") == DEVICE), None)
        return found

    def _pick_device(self):
        """An active device, else this computer's spotifyd ("Squelch"), else anything online."""
        found = self._heal_spotifyd()
        return (next((d for d in found if d.get("is_active")), None)
                or next((d for d in found if d.get("name") == DEVICE), None)
                or (found[0] if found else None))

    @Slot(str, str)
    def playInContext(self, context_uri, track_uri):
        """Play a track inside its album/playlist so next/previous follow it."""
        self._expect(track_uri)
        self._play({"context_uri": context_uri, "offset": {"uri": track_uri}}, shuffle=False)

    @Slot(str, bool)
    def playContext(self, context_uri, shuffle):
        self._play({"context_uri": context_uri}, shuffle=shuffle)

    @Slot(str)
    def playLiked(self, track_uri):
        uid = self._lib.get("user", {}).get("id", "")
        self.playInContext(f"spotify:user:{uid}:collection", track_uri)

    @Slot(list, int)
    def playUris(self, uris, index):
        if 0 <= index < len(uris):
            self._expect(uris[index])
        start = max(0, min(index - 50, len(uris) - 200))      # the API takes up to ~200 uris
        self._play({"uris": uris[start:start + 200], "offset": {"position": index - start}}, shuffle=False)
