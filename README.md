# Fitocromo

An image and video viewer for Linux, built on [Genoma](https://github.com/AkusenArcade/Genoma) and part of the
[Bioma](https://github.com/AkusenArcade/Bioma) ecosystem.

Phytochrome is the pigment a plant sees light with. Bioma, Genoma, Rizoma,
Floema, Fitocromo.

One window, the picture full-bleed and nothing else at rest: the controls
come with the pointer and leave when it is still. Photos in every common
format (JPEG, PNG, WebP, GIF, SVG, HEIC, AVIF, JPEG XL, TIFF) and cameras'
raw files (ARW, CR2, CR3, NEF, RAF, ORF, RW2, PEF, DNG and others), upright
and in their own colours; videos decoded on the GPU, with their sound, audio
tracks, subtitles and speed, and where you left them.

On Arch, from the AUR:

```
paru -S fitocromo     # or yay
```

Or for this user, from a clone:

```
./install.sh          # ~/.local: fitocromo, its desktop entry and icon
./install.sh --here   # the same, running from this checkout
fitocromo [file or folder …]
```

A file opens with the pictures beside it; a second `fitocromo` sends its
file to the window already open.

## Keys

| | Pictures | Videos |
|---|---|---|
| Wheel, pinch | zoom where you point | |
| Drag | move | |
| Double click | fit ↔ 1:1 | full screen |
| Click | | play / pause |
| Space | the next one | play / pause |
| ← / → | the one before / after | −5 / +5 s |
| Home / End | the first / last | |
| + / − / 0 / 1 | zoom in, out, fit, 1:1 | |
| Ctrl+← / → | | the file before / after |
| ↑ / ↓ | | volume |
| M | | mute |
| `[` `]` | | slower, faster |
| `,` `.` | | frame by frame |
| R, Shift+R | turn | |
| S | slideshow | |
| F, F11 | full screen | full screen |
| I | info | info |
| Ctrl+C | copy | copy |
| Delete | to the trash | to the trash |
| Esc | closes the nearest thing open | |

The round button bottom-left opens the actions (also on right click): open
with, show in folder, copy, send to a device nearby, set as wallpaper,
trash. The logo bottom-right opens the settings: slideshow seconds, theme or
black around the picture, videos in a loop, and the switch that makes
Fitocromo the default for pictures and videos (off gives back the one
before).

## Needs

- Genoma 0.1.65 or later (g.picture with raw files, g.player, g.video).
- For most video codecs `gst-libav`; for decoding on the GPU
  `gst-plugin-va`; for AV1 and others `gst-plugins-bad`.
- "Set as wallpaper" and "Send to" talk to Bioma (1.0.0-beta.105 or later,
  with its Nearby cell for sending).

The plan it was built from is [`docs/plan.md`](docs/plan.md).

## License

MIT
