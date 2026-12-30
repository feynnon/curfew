# Momban's icon

A gate standing in the low sun. `draw.py` draws it and writes every file made from it:

```sh
design/icon/draw.py     # needs rsvg-convert (brew install librsvg)
scripts/build.sh        # copies the results into the app
```

| File | Made for |
|---|---|
| `app.svg` | 128 pixels and more |
| `small.svg` | less than 128 pixels: bigger sun, wider gate |
| `Resources/AppIcon.icns` | the app; holds 64 to 512 pixels, or macOS 26 puts it on a grey plate ([why](../../docs/research/2026-12-28-app-icon.md)) |
| `Resources/MenuBar.svg` | the menu bar, 16 points, one colour, macOS tints it |
| `extension/src/icons/` | Chrome, without the margin a Mac icon has |

`momban-komplett.html` shows the whole app with it (German).

## Colours

Sky, top to bottom: `#ffb469`, `#f2603f`, `#8c2b63`. Sun: `#fff3d9`, `#ffd08a`.
They belong to the icon. Bright at the edge and in the sun, so it can still be told apart at 14
pixels, in a sidebar. In the app only the ring's line has a colour (`docs/design.md`).

## Rules

- Clear space around the icon: a quarter of its width. Around the mark alone: the width of the gate.
- Smallest sizes: 16 points for icon and mark.
- The mark alone, without the tile, is one colour: black, white, or what the menu bar gives it.
- On a dark ground the tile stays as it is. No rim, no glow.
- Don't turn it, close the gate, put somebody in it, change the colours, add a badge or a
  shadow, or let it show a state.
- Next to the name: Host Grotesk 400, "Momban" with a capital M, its capitals half as high as the tile.
