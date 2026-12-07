"""Dev aid: a silent MPRIS player ("squelchtest") for testing Squelch without playing audio.

    .venv/bin/python tools/fake_player.py [cover.jpg]
"""

import sys
import time

from jeepney import DBusAddress, HeaderFields, MessageType, new_error, new_method_return, new_signal
from jeepney.bus_messages import message_bus
from jeepney.io.blocking import open_dbus_connection

PATH = "/org/mpris/MediaPlayer2"
ROOT, PLAYER = "org.mpris.MediaPlayer2", "org.mpris.MediaPlayer2.Player"
PROPS = "org.freedesktop.DBus.Properties"

TRACKS = [   # real songs, so lyrics lookups have something to find
    ("Heroes", "David Bowie", "\"Heroes\"", 371),
    ("Midnight Static", "Glass Harbor", "Low Tide Radio", 214),
    ("Northbound", "June Avenue", "Small Hours", 251),
]
art = "file://" + sys.argv[1] if len(sys.argv) > 1 else ""

state = {"i": 0, "playing": True, "pos": 0.0, "stamp": time.monotonic(),
         "volume": 0.6, "shuffle": False, "loop": "None"}


def position():
    p = state["pos"] + (time.monotonic() - state["stamp"] if state["playing"] else 0)
    return min(p, TRACKS[state["i"]][3])


def player_props():
    t, a, al, n = TRACKS[state["i"]]
    meta = {
        "mpris:trackid": ("o", f"/squelchtest/track/{state['i']}"),
        "mpris:length": ("x", n * 1_000_000),
        "xesam:title": ("s", t),
        "xesam:artist": ("as", [a]),
        "xesam:album": ("s", al),
    }
    if art:
        meta["mpris:artUrl"] = ("s", art)
    return {
        "PlaybackStatus": ("s", "Playing" if state["playing"] else "Paused"),
        "Metadata": ("a{sv}", meta),
        "Position": ("x", int(position() * 1_000_000)),
        "Volume": ("d", state["volume"]),
        "Shuffle": ("b", state["shuffle"]),
        "LoopStatus": ("s", state["loop"]),
        "Rate": ("d", 1.0), "MinimumRate": ("d", 1.0), "MaximumRate": ("d", 1.0),
        "CanGoNext": ("b", True), "CanGoPrevious": ("b", True), "CanPlay": ("b", True),
        "CanPause": ("b", True), "CanSeek": ("b", True), "CanControl": ("b", True),
    }


def root_props():
    return {"Identity": ("s", "Squelch Test"), "CanQuit": ("b", False), "CanRaise": ("b", False),
            "HasTrackList": ("b", False), "SupportedUriSchemes": ("as", []),
            "SupportedMimeTypes": ("as", [])}


def props_for(iface):
    return player_props() if iface == PLAYER else root_props()


def main():
    conn = open_dbus_connection(bus="SESSION")
    conn.send_and_get_reply(message_bus.RequestName(ROOT + ".squelchtest"))
    emitter = DBusAddress(PATH, interface=PROPS)

    def changed(*keys):
        p = player_props()
        conn.send(new_signal(emitter, "PropertiesChanged", "sa{sv}as",
                             (PLAYER, {k: p[k] for k in keys}, [])))

    def go(i):
        state.update(i=i % len(TRACKS), pos=0.0, stamp=time.monotonic())
        changed("Metadata", "PlaybackStatus")

    print("squelchtest running", flush=True)
    while True:
        msg = conn.receive()
        h = msg.header
        if h.message_type != MessageType.method_call:
            continue
        member = h.fields.get(HeaderFields.member)
        iface = h.fields.get(HeaderFields.interface)
        body = msg.body
        reply = None
        if iface == PROPS and member == "GetAll":
            reply = new_method_return(msg, "a{sv}", (props_for(body[0]),))
        elif iface == PROPS and member == "Get":
            props = props_for(body[0])
            reply = (new_method_return(msg, "v", (props[body[1]],)) if body[1] in props
                     else new_error(msg, "org.freedesktop.DBus.Error.UnknownProperty", "s", (body[1],)))
        elif iface == PROPS and member == "Set":
            _, name, (_, value) = body
            key = {"Volume": "volume", "Shuffle": "shuffle", "LoopStatus": "loop"}.get(name)
            if key:
                state[key] = value
                changed(name)
            reply = new_method_return(msg)
        elif iface == PLAYER:
            if member in ("PlayPause", "Play", "Pause"):
                state["pos"], state["stamp"] = position(), time.monotonic()
                state["playing"] = {"Play": True, "Pause": False}.get(member, not state["playing"])
                changed("PlaybackStatus")
            elif member == "Next":
                go(state["i"] + 1)
            elif member == "Previous":
                go(state["i"] - 1)
            elif member == "SetPosition":
                state["pos"], state["stamp"] = body[1] / 1e6, time.monotonic()
            elif member == "Seek":
                state["pos"], state["stamp"] = max(0, position() + body[0] / 1e6), time.monotonic()
            reply = new_method_return(msg)
        else:
            reply = new_method_return(msg)
        print(iface, member, body, flush=True)
        conn.send(reply)


if __name__ == "__main__":
    main()
