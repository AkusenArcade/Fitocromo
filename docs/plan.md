# Fitocromo — plan

Status: planned 2026-12-21; phases 0–5 built the same day. Pace: after Genoma's P3 Video
(`Genoma/docs/p3-video-plan.md`, phases 1 to 4 done the same day).

## 1. What it is

The image and video viewer of the Bioma suite, written in Luau on Genoma and
opened as a `g.window` (`app_id = "dev.akusen.fitocromo"`). Named for the
pigment a plant sees light with. Launchers find it as *Media player*,
*Image viewer*, *Video player* (GenericName and Keywords, as every suite app).

It shows one file at a time, full-bleed, and walks through the others beside
it. It changes no file in v1, except sending one to the trash when asked;
editing belongs to other programs (Stigma for screenshots).

Principles carried over from Bioma, where they make sense in an app:

- **At rest the interface does not speak.** A picture or a playing video is
  all there is. The controls come with the pointer (or a touch) and go after
  it is still; over a playing video the pointer hides too.
- **Movement means something.** Zoom and pan follow the hand (wheel, pinch,
  drag) at the monitor's rate; the move to the next picture follows the
  swipe's speed. The transport's line moves with the video's position.
  Nothing animates on a fixed beat with no value behind it.
- **Expanded forms grow from their origin.** Menus bud from their buttons;
  the info cell from its button.
- **Nothing is lost by accident** (Rizoma's rule): deleting goes to the trash,
  with Rizoma's trash service, and says so.

Looks: the rules of every Genoma app (no title bar, opaque ground, Bioma's
fonts, glyphs and RADIUS through the shared theme file, controls behind
buttons as floating cells, settings from the round logo button bottom-right).

## 2. Scope

**v1**

- Open: `fitocromo FILE…` (paths or file:// URIs). One file: it and the
  media in its folder, by name (natural order, as Rizoma sorts by default).
  Several files: those, in the order given. A folder: its media.
- Images: PNG, JPEG, WebP, GIF, SVG, AVIF, HEIC, JPEG XL, TIFF, BMP (the
  formats engine is decided in §8). Animated GIF, WebP and PNG play.
  Upright as their EXIF says; colours from their embedded ICC profile.
- Image view: fit to the window (the default), 1:1, zoom 1/16 to 16×
  anchored at the pointer or the pinch's centre, pan by dragging, double
  click/tap between fit and 1:1, rotation of the view by quarter turns
  (only the view: the file is not touched). SVG is drawn sharp at any zoom.
- Video: Genoma's `g.player` (zero copy where VA decodes it). Play/pause,
  seek on a line that scrubs (the frame at the pointer, as Rizoma's
  thumbnails), ±5 s, frame by frame while paused, volume and mute, rate
  0.25–4, audio track, subtitles (from the file or a file beside it) drawn
  in Bioma's expressive font, loop. Where it stopped is kept per file and
  offered again.
- Walking: ←/→, wheel over the edges, swipe, a filmstrip of the neighbours
  (thumbnails from `@genoma/thumbnails`) that comes with the controls.
- Fullscreen (F, double click on a video, F11), a slideshow (seconds per
  picture chosen in its cell; videos play through).
- Info cell: size, dimensions, date, type; for photos the camera, lens,
  exposure and place (EXIF; the place as coordinates and a link, no map).
- Actions: open with…, show in folder (FileManager1, Rizoma), copy (the
  picture or the file), send to a device nearby (Bioma's LocalSend, as
  Rizoma's "Send to"), set as wallpaper (Bioma's IPC), move to trash.
- Desktop: idle inhibited while a video plays; MPRIS while a video is open,
  so Bioma's media cell shows it and the media keys drive it.

**Later (not v1)**: HDR (tone mapping on SDR, passthrough on Stroma's HDR
outputs), Ultra HDR photos' gain maps, RAW files, edits written back
(crop, rotate saved losslessly), playlists and network streams, a casting
target, comparison of two pictures.

## 3. What Genoma already gives

- `g.window` with `fullscreen` and `on_fullscreen`.
- `g.player` / `g.video` (P3 phases 1–3): GPU path with dmabuf import,
  copy path, `fit`, rate, tracks, subtitles as text, rest when unseen.
- Video thumbnails (`genoma thumbnail-video`, P3 phase 4) and the thumbnail
  service with its queue.
- `g.image`: PNG, JPEG, WebP, GIF, SVG, animated frames, decoded at the
  exact size shown on a thread pool. Good for the filmstrip; not for zoom
  (see §4.1).
- The external picture node: `genoma:external/KEY/OPAQUE/u0,v0,u1,v1/WxH`,
  a crop of a GPU buffer drawn at a box's size. Zoom and pan are a crop.
- Pointer and touch: `on_move`, `on_drag`, `on_wheel`, `on_pinch`,
  `on_swipe`, `on_fling`.
- `@genoma/thumbnails`, `@genoma/mime`, `@genoma/apps` (open with),
  `files` and the trash service, the clipboard, `g.dbus.serve` (MPRIS).

## 4. What Genoma needs

1. **A still as a GPU picture**: `g.picture { src = path }`, an object like
   the player (`frame`, `width`, `height`, `frames`/`playing` for animated
   ones, `error`), decoded once at full size on a thread and brought to the
   renderer as an external buffer; `g.video` (renamed or aliased
   `g.frame`) shows either. A new prop on it, `view = {x, y, w, h}` in the
   picture's pixels, sets the crop: zoom and pan never decode again.
   Beyond the GPU's largest texture (16384 on both machines) the picture is
   decoded smaller, and said so in the info cell.
2. **Orientation**: EXIF orientation applied at decode, in `g.picture`,
   `g.image` and the thumbnail service (phone photos lie sideways today).
3. **Colour**: an embedded ICC profile converted to sRGB at decode
   (the ICC work of 2026-12-15 has the transforms). Wide gamut on screens
   that have it comes with HDR, later.
4. **Formats**: the engine chosen in §8, the same one for `g.image`,
   `g.picture` and the thumbnail service.
5. **Video**: `player:step(n)` (GStreamer's step event, frame by frame while
   paused); `player:still()` writing the frame shown to a PNG (for copy).
6. **EXIF fields** for the info cell: `@genoma/mime` or a small
   `g.picture` field, `exif`, read with kamadak-exif.
7. **Idle inhibit**: `g.window { inhibit_idle = bool }`
   (zwp_idle_inhibit_manager_v1; niri, Hyprland, Umbriel and Stroma all
   have it).

*Phase 0 built 2026-12-21* (Genoma afb316a, 04c8737 and the next): genoma-picture
(formats, orientation, ICC, EXIF `taken`), g.picture with its halved copies, g.video's
`view`, `player:step`/`player:still`. Idle inhibit was there already: the node prop
`inhibit_idle`. The renderer's textures are 8192 a side as it opens the device; larger
pictures are decoded down to it (`reduced`).

Each lands in Genoma with its Luau binding, `api.luau`, the reference, the
CHANGELOG and tests, before the app uses it.

## 5. Interface

The picture fills the window on the theme's background colour (opaque; the
compositor's transparency is the user's). Nothing else at rest.

With the pointer moving (or a touch), and for 2 s after it stops:

- **Foot cell**, bottom centre: for an image, ‹ name › and the position
  (12 / 48); for a video, play/pause, the line (position, buffered, scrub
  preview above it), time, volume. Buttons in Bioma's styles; the line in
  the primary colour.
- **Filmstrip**: above the foot cell, the neighbours' thumbnails, the one
  shown marked in the secondary colour (what is chosen), scrolled to keep it
  in the middle.
- **Corner buttons**, round, in Bioma's style: top-right fullscreen;
  bottom-left info; bottom-right the logo, the settings cell (slideshow
  seconds, loop, the default-app switch, the background: theme or black).
  A video adds its tracks button (audio, subtitles, rate) beside the foot
  cell; it opens as a floating cell budding from it.
- Over a playing video the pointer hides with the controls.

Subtitles: centred low, Bioma's expressive font, text colour on a capsule of
the background at 0.6, lifted above the foot cell while it is out.

Keys: ←/→ (previous, next; in a video ±5 s, Ctrl for the next file),
Space (play/pause; on an image the next), +/−/0/1 (zoom, fit, 1:1),
R/Shift+R (rotate the view), F/F11 (fullscreen), Escape (out of fullscreen,
else nothing: the window is closed by the compositor's own key), I (info),
M (mute), ↑/↓ (volume), [ ] (rate), , . (frame by frame), Delete (trash),
Ctrl+C (copy), Home/End (first, last).

Touch: swipe to walk, pinch to zoom, drag to pan when zoomed, tap for the
controls, double tap fit/1:1.

## 6. Memory and speed

- The picture shown is full size on the GPU (a 50 MP photo is 200 MB);
  its two neighbours are prepared at the window's size and grow to full when
  shown. One player at most: a video next door is only its thumbnail until
  it is shown.
- The first picture is on screen before its folder is read whole; the
  folder is listed with `g.folder` and watched (a file added appears in the
  walk, one removed leaves it).
- Zoom and pan at the monitor's rate, ambient motion ≤ 60 fps (Akusen's rule, 2026-12-16).

## 7. Phases

0. **Genoma**: §4.1 picture and view, §4.2 orientation, §4.3 ICC, §4.4
   formats; tested headless with snapshots of rotated, profiled and large
   files. Then §4.5–4.7.
1. **Rizoma's preview first** (the simple form): the preview pane (Space)
   plays a video muted with its line, unmuted by a click, and shows a picture
   with `g.picture` upright; Enter opens Fitocromo on it.
   *Built 2026-12-21* (Rizoma fcbdfaa): a video plays in the preview, muted, looping; a click
   gives it sound (Bioma's sound glyph says which), the line under it seeks by press or drag.
   Pictures stay on their thumbnails there (x-large, now upright and in sRGB through
   genoma-picture): a full g.picture for a 288-wide pane would hold a 50 MP photograph on the
   GPU for nothing. Enter opens the default app, Fitocromo once it is the default (phase 5).
   *The floating form was owed* (agreed 2026-12-18, missed here): built 2026-12-21 as Rizoma's
   glance (Rizoma 5445715, `ui/glance.luau`): Space on a picture or a video opens a popup over
   everything, growing from the entry, drawn as Fitocromo draws (g.picture, g.player); the
   keyboard stays with Rizoma, Enter opens Fitocromo. The pane opens only from its button.
2. **Images**: window, open, walk, fit/zoom/pan/pinch, rotation, animated,
   SVG, prefetch, fullscreen, keys. Measured on his 4K and 50 MP files.
   *Built 2026-12-21*: `genoma/` (shell, core/walk, ui/view, ui/foot; look and
   controls copied from Rizoma), the launcher `fitocromo` (one window: a file
   goes to the open one through `genoma ipc fitocromo open`), `install.sh
   --here`, the desktop file (no MimeType until phase 5). Zoom is a part of
   the picture already on the GPU (g.video's view), from 1/4 of the fit to
   16 screen units a pixel, held where the pointer or the fingers are; the
   wheel zooms by steps and pans when smooth, a drag pans, a double click
   goes between fit and one pixel a unit, a swipe walks when fitted. Three
   g.picture hold the one shown and its neighbours. Animated files play in
   g.image, fitted, not zoomed. The foot (‹ name n/N ›) and the whole-screen
   button come with the pointer and go 2 s after it. Keys: ←/→ Space
   BackSpace PageUp/Down, Home/End, + − 0 1, R/Shift+R, F/F11, Escape.
   Tested in snapshots: orientation, HEIC/AVIF/JXL/P3/SVG/GIF, a 25 MP
   photo fitted, 1:1, zoomed by keys and wheel, panned, turned, a folder
   asked through IPC, an empty one. Genoma acfd4d3 came of it (a faded
   glass left its frost behind).
3. **Video**: the player in the window, foot cell, scrub, tracks cell,
   subtitles, frame steps, resume, idle inhibit, MPRIS.
   *Built 2026-12-21* (ui/play.luau, core/resume.luau, core/mpris.luau; Genoma ed83f6b
   for the hidden pointer): one player for the window, opened when a video is shown and
   closed when it is left. The foot: play/pause, the time, the line (press or drag seeks
   exactly; the frame at the pointer above it, from a second muted player whose seeks are
   spaced 80 ms), the length, the sound (wheel over it for the volume) and its slider, the
   tracks button; its cell: sound tracks, subtitles (off or one), speed. Subtitles low in
   the expressive voice on the background at 0.6, as wide as their longest line, lifted
   while the foot is out. Where each video was left is kept in
   $XDG_STATE_HOME/fitocromo/places.json (left after 10 s and before the last 15 s, the
   last 300) and taken up again, "From 0:03" with a way back to the start. Idle inhibited
   while it plays; the pointer hidden over it with the controls. MPRIS
   (org.mpris.MediaPlayer2.fitocromo) only while a video is shown. Keys on a video: Space/K,
   ←/→ ±5 s, Ctrl+←/→ the next file, ↑/↓ volume, M, [ ], , . (frames), Home; a click
   plays/pauses, two the whole screen; the wheel seeks ±5 s.
   Tested in snapshots on a private bus, muted: playing, subtitles, tracks named, speed,
   the frame at the pointer, resume, image ↔ video, MPRIS GetAll/PlayPause/SetPosition.
   The hidden pointer and the sound are for his try.
4. **Comfort**: filmstrip, info cell, slideshow, actions (open with, show in
   folder, copy, send nearby, wallpaper, trash).
   *Built 2026-12-21* (ui/strip, ui/info, ui/menu, core/actions; Bioma's `wallpaper set`
   IPC): the filmstrip above the foot, pictures only (over a video that room is the frame at
   the pointer's), as many neighbours as 70% of the width holds (7 a side at most), the one
   shown under the foot's centre and rimmed in the secondary colour; round buttons bottom
   left: info (type, size, dimensions, length, taken, camera, lens, exposure, place as
   coordinates with an OpenStreetMap link, modified) and actions (open with…, show in folder
   by FileManager1, copy: the picture's content or the file, send to a device nearby by
   Bioma's IPC when its cell sees one, set as wallpaper by Bioma's IPC, move to trash and on
   to the next); the right button opens the actions where the pointer is. Slideshow from the
   round button top right or S: 5 s a picture, videos played through, round and round, the
   session kept awake. Keys: I, S, Delete, Ctrl+C; Escape closes the nearest (menu, info,
   tracks, slideshow, whole screen). The slideshow's seconds go to the settings cell
   (phase 5). Notices top centre.
   Tested in snapshots: info of a photo with made-up EXIF and of a video, the menu and
   "Open with" (the programs of the type, the default first), the strip centred, the
   slideshow advancing, the trash (a scratch XDG_DATA_HOME) and the next shown. Copy, show
   in folder, send and wallpaper are for his try.
5. **Desktop**: launcher script, desktop file (MimeType image/* and video/*,
   GenericName, Keywords), the app's glyph chosen with him, default-app
   switch in its settings (puts back what was before, as Rizoma's); Bioma's
   Settings → Apps lists it under IMAGES and VIDEO.
   *Built 2026-12-21*: the glyph is his choice, a leaf with a ray (a four-point spark, the
   ray from it to the leaf), on the suite's round tile in the red phytochrome reads
   (assets/fitocromo.svg; genoma/icons/fitocromo.svg the plain one). The desktop file names
   28 types (the formats genoma-picture reads, the usual video containers); install.sh
   installs the icon. The round button with the glyph, bottom right, opens the settings
   cell: the slideshow's seconds (3, 5, 10, 20), what is around a picture (the theme's
   background or black), videos that loop (not in a slideshow), and the default switch:
   each type set in mimeapps.list, what opened it before kept in config.json and put back
   when switched off. Bioma's Settings → Apps lists it with no change of Bioma's: that page
   asks @genoma/mime which programs open each type.
6. **Packaging**: AUR, `arch=any`, depends on `genoma` at the version with
   phase 0; `gst-plugin-va`, `gst-libav` optional, as Genoma's.

Verification: `genoma snapshot` with scratch folders of test media
(orientations 1–8, a profiled photo, a 50 MP photo, animated files, the
P3 clips); pointer and pinch steps; the 4K HLG phone video; live runs
on HDMI-A-1 only after the offscreen ones pass.

## 8. Decisions (2026-12-21)

1. **Formats engine**: the `image` crate Genoma has, plus `jxl-oxide` (JPEG
   XL), AVIF through `dav1d` and HEIC through `libheif` (optional
   dependencies). In-process for files the user chose; the thumbnail service
   keeps its sandbox. Not glycin.
2. **One window**: a file opened while Fitocromo is open is shown in the open
   window (IPC socket `fitocromo`, as Rizoma's); Ctrl+N or a launcher flag
   for a second window.
3. **Background**: the theme's background colour by default (black only as
   a setting).
4. **The app's glyph**: chosen with Akusen at phase 5.

## 9. Open

Nothing at the moment.
