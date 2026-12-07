.pragma library

// The Spotify library as menu items, shared by the click-wheel screens (Lcd) and the
// touch screens (TouchScreen). Items: { label, value: fn, chevron, icon, action }.
//
// nav (from the screen): open(kind, arg, title), message(title, heading, body),
//                         nowPlaying(), spotifySettings()

// these pages show as Cover Flow instead of a list
var flowKinds = ["playlists", "playlist", "songs", "artistSongs"]

function none(label) { return [{ label: label }] }

function gate(sp, nav) {
    if (!sp.signedIn)
        return [{ label: "Sign In to Spotify", chevron: true, action: () => nav.spotifySettings() }]
    return null
}

function songs(list, play, nav) {
    if (list.length === 0) return none("No songs")
    return list.map((t, i) => ({
        label: t.name,
        sub: t.artist,
        art: t.art,
        length: t.length || 0,
        action: () => { play(t, i); nav.nowPlaying() },
    }))
}

function items(sp, kind, arg, nav) {
    const g = gate(sp, nav)
    if (g) return g
    const loading = sp.syncing ? "Loading your library…" : null

    switch (kind) {
    case "playlists": {
        const list = sp.playlists()
        if (list.length === 0) return none(loading || "No playlists")
        return list.map(p => ({ label: p.name, art: p.art, icon: "queue_music", chevron: true,
                                action: () => nav.open("playlist", p, p.name) }))
    }
    case "playlist": {
        const p = arg
        const head = [
            { label: "Shuffle", icon: "shuffle", action: () => { sp.playContext(p.uri, true); nav.nowPlaying() } },
        ]
        if (!p.owned)   // Spotify only lists the songs of playlists you own
            return [{ label: "Play", icon: "play_arrow", action: () => { sp.playContext(p.uri, false); nav.nowPlaying() } }]
                .concat(head)
        const tracks = sp.playlistTracks(p.id)
        if (tracks === null || tracks === undefined) return head.concat(none("Loading…"))
        return head.concat(songs(tracks, t => sp.playInContext(p.uri, t.uri), nav))
    }
    case "artists": {
        const list = sp.artists()
        if (list.length === 0) return none(loading || "No artists")
        return list.map(name => ({ label: name, icon: "person", chevron: true,
                                   action: () => nav.open("artist", name, name) }))
    }
    case "artist": {
        const name = arg
        const albums = sp.artistAlbums(name)
        return [{ label: "All Songs", icon: "music_note", chevron: true, action: () => nav.open("artistSongs", name, name) }]
            .concat(albums.map(a => ({ label: a.name, icon: "album", chevron: true,
                                       action: () => nav.open("album", a, a.name) })))
    }
    case "artistSongs": {
        const list = sp.artistSongs(arg)
        const uris = list.map(t => t.uri)
        return songs(list, (t, i) => sp.playUris(uris, i), nav)
    }
    case "albums": {
        const list = sp.albums()
        if (list.length === 0) return none(loading || "No saved albums")
        return list.map(a => ({ label: a.name, sub: a.artist, icon: "album", chevron: true,
                                action: () => nav.open("album", a, a.name) }))
    }
    case "album": {
        const a = arg
        return songs(sp.albumTracks(a.id), t => sp.playInContext(a.uri, t.uri), nav)
    }
    case "songs": {
        const list = sp.songs()
        if (list.length === 0) return none(loading || "No liked songs")
        return songs(list, t => sp.playLiked(t.uri), nav)
    }
    case "genres":
        return none("Spotify doesn't share genres")
    }
    return none("")
}

// Settings › Sources › Spotify
function settings(sp, nav) {
    if (!sp.configured)
        return [{ label: "No Spotify app set up", action: () => nav.message("Spotify", "Spotify app needed",
            "Make an app at developer.spotify.com/dashboard with the redirect URI http://127.0.0.1:8898/login, "
            + "then put its Client ID in ~/.config/squelch/spotify.json.") }]
    if (!sp.signedIn)
        return [
            { label: "Sign In", chevron: true, action: () => { sp.login(); nav.message("Spotify", "Sign In",
                "Finish signing in in your browser. Your library loads here as soon as you're done.") } },
        ]
    const again = sp.needsReauth ? [
        { label: "Sign In Again", chevron: true, value: () => "New permissions", action: () => { sp.login(); nav.message("Spotify", "Sign In Again",
            "Squelch now asks to edit your playlists too (so it can reorder them for you). Finish signing in in your browser.") } },
    ] : []
    return again.concat([
        { label: "Account", value: () => sp.user },
        { label: "Library", chevron: true, value: () => sp.syncing ? "Syncing…" : "",
          action: () => nav.message("Spotify", sp.syncing ? "Syncing…" : "Your Library", sp.status) },
        { label: "Sync Now", action: () => sp.sync() },
        { label: "Sign Out", action: () => sp.logout() },
    ])
}
