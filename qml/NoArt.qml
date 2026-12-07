import QtQuick

// Placeholder cover: a gradient with a music note (from the theme, so it suits light and dark)
Rectangle {
    property real u: 1
    property var t: null
    gradient: Gradient {
        GradientStop { position: 0; color: t ? t.noArtTop : "#e9ebee" }
        GradientStop { position: 1; color: t ? t.noArtBottom : "#b9bec5" }
    }
    Text {
        anchors.centerIn: parent
        text: "♫"
        color: t && t.dark ? "#c9ccd1" : "white"
        font.pixelSize: Math.min(parent.width, parent.height) * 0.5
        style: Text.Raised
        styleColor: t ? t.noArtNote : "#8d939b"
    }
}
