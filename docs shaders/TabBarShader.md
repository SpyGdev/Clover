What's new
The app version each part of the contract first shipped in, newest first; a stable release has everything from the betas before it. A shader that lists a use from a newer version is left out of older apps' lists, and one that gets there anyway is set aside as "Needs a newer Chroma".

Not released
HDR: values over 1 brighter than white on screens that can show it ("hdr", HDR), in the player and the tab bar (C6)
1.2.0 beta 4
Tab bar: the shader keeps drawing 2.5 s after a pause (was 1.6 s), so what the last beats started runs out; a tab pick or a press keeps it at full rate for 2.5 s; while a track plays with nothing touched it draws at most 30 frames a second (C10)
1.2.0 alpha 4
Images: up to four of your own images, sprite sheets and mips ("images", Images); tab bar shaders ("kind": "bar", Part C); the landscape player's layouts in focus and the elements; the debugger tells you why a GPU stopped a shader (When the GPU stops a shader)
1.1.0 beta 4
Touch, layout, state, smooth values, texts and libraries ("touch", "layout", "state", "smooth", "texts", libs); the album's disc, the artist's logo and photo, a blurred cover and the beat's phase ("disc", "logo", "photo", "mips", "phase"); the device ("device"); 32 params in groups ("params32"); sources up to 128 KB
1.0.0 beta 2
Lyrics in a player shader ("lyrics")
1.0.0 beta 1
The contract: the function, the frame, the cover, params, "clip", "tilt", "previous", "text"
The function
fn chroma(uv: vec2f) -> vec4f
Called once per pixel. uv is the pixel's centre in the unit square of the drawn area, (0, 0) bottom left, (1, 1) top right. Return display (sRGB-encoded) values, the way Shadertoy's are: rgb is clamped to 0..1 (to the screen's headroom with "hdr", HDR below), alpha is ignored, NaN becomes 0. The signature must be exactly this.

Everything else is ordinary WGSL: helper functions, struct, alias, const, var<private>.

Coordinates
uv
0..1 across the drawn area, y up. Not square: the area is usually portrait
chromaPoint(uv)
vec2f
centred on frame.focus (where the cover sits), 1 = half the shorter side, y up, square units
chromaPixel()
f32
one pixel in chromaPoint units, for anti-aliased edges
frame.focusRadius
how far the cover reaches from the focus, in chromaPoint units
Inputs: frame.<name>
frame.resolution
vec2f · px
size of the drawn area in pixels
frame.focus
vec2f · uv
where the cover is (0.5, 0.5 when there is none)
frame.focusRadius
f32 · chromaPoint units
the cover's reach (0.7 when there is none)
frame.time
f32 · s
seconds drawn; runs across shader switches, stops while not drawing
8.3
frame.deltaTime
f32 · s, 0..0.1
time since the previous frame
frame.frameIndex
u32 · 0..
frames since this shader loaded or the size changed; previous is 0 at frame 0
frame.motion
f32 · s
a clock that runs faster the louder the song (0.35 to 1.25 × real time)
frame.level
f32 · 0..1
loudness
0.59
frame.bass
f32 · 0..1
under 150 Hz
0.72
frame.mid
f32 · 0..1
150 Hz–2 kHz
0.34
frame.treble
f32 · 0..1
2–12 kHz
0.38
frame.beat
f32 · 0..1
1 on a detected beat, fading out (×e^−5t)
0.43
frame.beatCount
f32 · 0..
beats so far
16.0
frame.bpm
f32 · 0 or about 50..182
tempo; 0 while unknown
118
frame.energy
f32 · 0..1
loudness over the last few seconds
0.50
frame.brightness
f32 · 0..1
where the sound's weight sits from low to high (spectral centroid)
0.42
frame.position
f32 · s
seconds into the track
frame.duration
f32 · s
the track's length, 0 when unknown
frame.progress
f32 · 0..1
position / duration, 0 when unknown
frame.playing
f32 · 0..1
1 playing, 0 paused, eased over ~0.3 s
1.00
frame.sinceTrackChange
f32 · s
since this track came on (or the visualizer opened)
frame.trackSeed
f32 · 0..1
stable per track, for per-song variation
frame.tilt
vec2f · −1..1
phone tilt from how it is held: x > 0 the right side went down, y > 0 the top went down (away). 0 unless "tilt" is in uses
frame.clipReady
f32 · 0..1
the clip texture holds the animated artwork; eased ~0.4 s. 0 unless "clip" is in uses
frame.textReady
f32 · 0 or 1
the text texture holds this track's rows. 0 unless "text" is in uses
frame.textAspect
vec4f · 0..8
width ÷ height of the title (x), artist (y) and album (z) rows; w is 0
frame.color0
vec4f · sRGB 0..1
the cover's most vivid colour (alpha 1)
frame.color1
vec4f · sRGB 0..1
a second colour, far round the colour wheel from it
frame.color2
vec4f · sRGB 0..1
the cover's overall shade, dimmed
frame.accent
vec4f · sRGB 0..1
the app's accent colour (it may follow now playing)
frame.key
array<vec4f, 3> · 0..1
strengths of the 12 pitch classes; read with chromaKey
frame.paramSlots
array<vec4f, 4>
the manifest's params; read as params.<id> or chromaParam
frame.lyricsReady
f32 · 0..1
the lyrics rows and times hold this track's lines; eased ~0.4 s. 0 unless "lyrics" is in uses, for a track without timed lyrics, and while the host shows lyrics of its own over the shader
frame.lyricsTiming
f32 · 0, 1, 2
2 every word timed by the lyrics' source, 1 only the lines timed and the words' times estimated from them, 0 while not ready
frame.lyricIndex
f32 · −1..
the current line's index in the track: the last line that has started, −1 before the first
frame.lyricCount
f32 · 0..
lines in the track
frame.lyricLines
array<vec4f, 4>
one per lyrics row (0 the line before the current one, 1 the current line, 2 the next, 3 the one after it): x start and y end in s on position's clock, z the row's width over its height (0 for an empty row), w its word count (0..24)
frame.lyricWords
array<vec4f, 96>
row r's word i at r * 24 + i (read with chromaLyricWord): x and y where the word's glyphs start and end in the row's units, z and w when it is sung, in s on position's clock
frame.safeArea
vec4f · uv, 0..1
the screen's safe-area insets over the drawn area: x top, y right, z bottom, w left (the status bar or Dynamic Island, the home indicator). Only with "device" in uses
frame.isTablet
f32 · 0 or 1
1 on an iPad. Only with "device"
frame.aspectRatio
f32
the drawn area's width over its height: about 0.46 on an iPhone held upright, 0.69 to 0.75 on an iPad, above 1 in landscape. Only with "device"
frame.pixelsPerPoint
f32
pixels drawn per screen point, the screen's scale times scale (an iPhone at scale 0.6: 1.8), for sizes in points. Only with "device"
frame.landscape
f32 · 0 or 1
1 while the interface is landscape. Only with "device"
frame.touches
array<vec4f, 4> · uv
per finger slot: x, y in uv (may lie outside 0..1), phase (0 none, 1 down and still this frame, 2 moved this frame, 3 released), id (1, 2, … new per finger; 0 none). Only with "touch"
frame.touchTimes
array<vec4f, 4> · s, uv/s
per slot: seconds since down, seconds since up (0 while down), velocity x, y in uv a second (kept from the release after it)
frame.tap
vec4f
the last tap: x, y in uv, seconds since it (10000 before any), taps in its streak (1, 2 a double tap, …)
frame.touchCount
f32 · 0..4
fingers down now
frame.touchDown
f32 · 0..1
eased toward 1 over 0.12 s while any finger is down
frame.sinceTouch
f32 · s
since a finger last went down, moved or went up; 10000 before any
frame.pinch
f32
the first two fingers' distance over theirs when the second went down; 1 with fewer
frame.tapCount
f32
taps
frame.downCount
f32
fingers down and fingers up since the shader loaded (counting up
frame.upCount
f32
never reset by a resize)
frame.newTaps
f32
the same events since the last frame drawn: above 0 on exactly one frame per event, so if (frame.newTaps > 0.0) in chromaUpdate handles each tap once
frame.newDowns
f32
the same events since the last frame drawn: above 0 on exactly one frame per event, so if (frame.newTaps > 0.0) in chromaUpdate handles each tap once
frame.newUps
f32
the same events since the last frame drawn: above 0 on exactly one frame per event, so if (frame.newTaps > 0.0) in chromaUpdate handles each tap once
frame.tapElement
**i32**
the element (CHROMA_ELEMENT_*) the last tap went down on, and the one under the finger that went down last; −1 for empty space, and always −1 without "layout" too
frame.downElement
**i32**
the element (CHROMA_ELEMENT_*) the last tap went down on, and the one under the finger that went down last; −1 for empty space, and always −1 without "layout" too
frame.touchElements
**vec4i**
per finger slot: the element it went down on, −1 none (or an empty slot, or without "layout")
frame.elementRects
array<vec4f, 32> · uv
the player's elements by id (CHROMA_ELEMENT_*): x, y of the bottom left corner, width, height; zeros for one this player hasn't. Only with "layout"
frame.elementStates
array<vec4f, 32>
per element: visible 0..1, pressed 0..1 (eased), on 0..1, seconds since it was last pressed (10000 never)
frame.tiltSmooth
vec2f · −1..1
tilt eased over 0.35 s, for slow parallax. Only with "smooth" and "tilt"
frame.levelSmooth
f32 · 0..1
level and bass eased over 0.3 s both ways
frame.bassSmooth
f32 · 0..1
without the snap of the attack. Only with "smooth"
frame.labelRects
array<vec4f, 8> · 0..1
per manifest text: where it is in the labels texture (x, y, width, height, top left origin). Read with chromaLabel. Only with "texts"
frame.labelSizes
array<vec4f, 8> · uv
per manifest text: width, height in uv at its manifest size, width over height, 1 once drawn (0 before)
frame.labelChars
array<vec4f, 2>
per manifest text (slot s at [s / 4][s % 4]): the characters it shows, "…" counting as one. Read with chromaLabelChars
frame.discReady
f32 · 0..1
the disc textures hold this track's CD; eased ~0.4 s. Only with "disc"
frame.discReal
f32 · 0 or 1
1 when the print is the album's own CD art, 0 when the app drew the disc from the cover
frame.logoReady
f32 · 0..1
the logo texture holds the first artist's mark; eased ~0.4 s. Only with "logo"
frame.logoAspect
f32 · 0..
the mark's width over its height, 0 without one: chromaLogo's box is this wide and 1 high
frame.logoReal
f32 · 0 or 1
1 when the mark is the artist's logo, 0 when it is their name drawn as white text
frame.photoReady
f32 · 0..1
the photo texture holds the first artist's photo; eased ~0.4 s. Only with "photo"
frame.beatPhase
f32 · 0..1
where the song is in its beat: 0 on the beat, rising to 1 just before the next; 0 while unknown. Only with "phase"
0.36
frame.beatConfidence
f32 · 0..1
how firmly beatPhase holds the song's beat: near 1 on a steady beat, low on loose or beatless music, 0 while bpm is 0
1.00
frame.imageReady
vec4f · 0..1
per image slot (imageReady[images.<id>]): its texture holds the manifest's image; eased ~0.4 s, 0 for a slot without one. Only with "images"
frame.imagesReady
f32 · 0..1
the lowest imageReady of the manifest's images: all of them are in
frame.headroom
f32 · 1..4
how many times brighter than white the screen shows now, in linear light; 1 when it can't. Only with "hdr"; at most 2 in the tab bar
Colours ease over ~0.6 s when the cover changes.

Textures and helpers
chromaSpectrum(x: f32)
f32
0..1 spectrum at x 0..1 (30 Hz → 16 kHz, log scale), linear between its 128 bands
chromaWave(x: f32)
f32
−1..1 oscilloscope at x 0..1 (256 points, ~11 ms, held still on a steady note)
chromaCover(uv)
vec4f
the cover (square, 256 px) at uv, y up; grey (40, 40, 46) while there is none
chromaCoverBlur(uv, blur: f32)
vec4f
the cover blurred: blur 0 is chromaCover, 1 the whole cover as one colour. With "mips"
chromaClip(uv)
vec4f
the animated artwork's current frame stretched over uv; black until clipReady
chromaArtwork(uv)
vec4f
the square artwork: the cover, crossing to the clip's centre square as clipReady rises
chromaText(p: vec2f, row: i32)
f32
0..1 coverage of a text row (0 title, 1 artist, 2 album) at p in the row's own box: x from 0 to frame.textAspect[row], y from 0 (row bottom) to 1 (row top). 0 outside. Text is white-on-nothing; colour it yourself
chromaLyric(p: vec2f, row: i32)
f32
0..1 coverage of a lyrics row (0 the line before, 1 the current line, 2 the next, 3 the one after) at p in the row's own box: x from 0 to frame.lyricLines[row].z, y from 0 (row bottom) to 1 (row top). 0 outside. White-on-nothing like chromaText
chromaLyricWord(row: i32, i: i32)
vec4f
word i (0..23) of a lyrics row: x from, x to (row units), start, end (s)
chromaLyricSung(row: i32, i: i32)
f32
0..1 how much of word i of a row has been sung, by position
chromaLyricWordAt(row: i32, x: f32)
i32
the word of a row under x (row units), the space after a word counting as its; −1 off the words
CHROMA_LYRIC_WORDS
24, the words a row holds
chromaPrevious(uv)
vec4f
what this shader returned at uv last frame, for trails and feedback; 0 at frame 0 and without "previous"
chromaKey(i: i32)
f32
pitch class i (0 C, 1 C♯ … 11 B), wrapping (chromaKey(r + 7) is the fifth)
chromaParam(i: i32)
f32
param slot i (0..15, clamped; 0..31 with "params32")
chromaSafeArea(uv)
f32
1 inside the screen's safe area, 0 under the system's bars (frame.safeArea). Only with "device"
chromaElement(id: i32)
vec4f
element id's rect in uv (x, y bottom left, width, height). With "layout"
chromaElementState(id: i32)
vec4f
element id's visible, pressed, on, seconds since pressed. With "layout"
chromaElementSdf(uv, id: i32, radius: f32)
f32
signed distance from uv to element id's box with corners rounded by radius, both in chromaPoint units (square), negative inside; 10000 for a missing element. With "layout"
chromaInside(uv, id: i32)
f32
1 inside element id's rect, else 0. With "layout"
chromaElementUv(uv, id: i32)
vec2f
uv in element id's rect, 0..1 from its bottom left. With "layout"
CHROMA_ELEMENT_*
element ids (table below), 32
CHROMA_ELEMENTS
element ids (table below), 32
chromaState(slot: u32)
vec4f
the shader's memory, slot 0..15 (CHROMA_STATE_SLOTS). With "state"
chromaLabel(uv, slot: i32, rect: vec4f)
vec4f
the manifest's text slot (or labels.<id>) stretched over rect (x, y bottom left, width, height in uv): premultiplied white, 0 outside. With "texts"
chromaLabelSize(slot: i32)
vec2f
that text's width and height in uv at its manifest size. With "texts"
chromaDisc(uv)
vec4f
the album's CD from above, uv over the disc's square: its print, premultiplied; 0 outside the disc, in its hole and outside the square. With "disc"
chromaDiscMaterial(uv)
vec3f
what the disc is made of there: x bare metal, y roughness, z clear plastic, each 0..1; 0 outside the disc. With "disc"
chromaLogo(p: vec2f)
vec4f
the artist's logo (or name) at p in the mark's own box: x from 0 to frame.logoAspect, y from 0 (bottom) to 1 (top). Premultiplied; 0 outside. With "logo"
chromaLogoFit(uv, rect: vec4f)
vec4f
the mark as large as fits in rect (x, y bottom left, width, height in uv), centred, never stretched. With "logo"
chromaPhoto(uv)
vec4f
the artist's photo (square, 512 px) at uv, y up; grey (40, 40, 46) while there is none. With "photo"
chromaPhotoBlur(uv, blur: f32)
vec4f
the photo blurred, as chromaCoverBlur blurs the cover. With "photo"
chromaImage(i: i32, uv)
vec4f
the manifest's image i (images.<id>) at uv 0..1 over it, y up: premultiplied, 0 outside it. With "images" (Images below)
chromaSprite(i: i32, index: i32, uv)
vec4f
cell index of image i's sheet (frames; left to right, the top row first, wrapping) at uv 0..1 over the cell; never bleeds into a neighbour. With "images"
chromaImageTile(i: i32, uv)
vec4f
image i repeated, one copy per unit of uv, seamless for both filters. With "images"
chromaImageFit(i: i32, uv, rect: vec4f)
vec4f
image i as large as fits in rect (x, y bottom left, width, height in uv), centred, never stretched, as chromaLogoFit. With "images"
chromaImageBlur(i: i32, uv, blur: f32)
vec4f
image i blurred: blur 0 sharp, 1 the whole image as one colour, for an image with "mips"; chromaImage for one without. With "images"
chromaImageSize(i: i32)
vec2f
image i's size in pixels and its sheet's columns and rows, from the manifest (known before the image is in); 0 and 1 for a slot without one. With "images"
chromaImageFrames(i: i32)
vec2f
image i's size in pixels and its sheet's columns and rows, from the manifest (known before the image is in); 0 and 1 for a slot without one. With "images"
images.<id>
each image's slot by id (0..3, its place in the list), the number of images. With "images"
CHROMA_IMAGE_COUNT
each image's slot by id (0..3, its place in the list), the number of images. With "images"
chromaHash(p: vec2f)
f32
0..1 hash
chromaNoise(p: vec2f)
f32
0..1 smooth value noise
CHROMA_PI
π, 2π
CHROMA_TAU
π, 2π
The textures and the sampler are globals too, for sampling yourself: chromaCoverTexture, chromaClipTexture, chromaTextTexture, chromaSoundTexture, chromaPreviousTexture, chromaLyricsTexture and, with their uses, chromaDiscTexture, chromaDiscMaterialTexture, chromaLogoTexture, chromaPhotoTexture, chromaImage0Texture … chromaImage3Texture (image slot 0..3; all texture_2d<f32>, top row first, so flip y: vec2f(uv.x, 1.0 - uv.y)) and chromaSampler (linear, clamp to edge, linear between mip levels). Only the cover with "mips", the photo and an image with "mips": true have mipmaps; every other texture has one level, whatever level is asked for: use textureSampleLevel(t, chromaSampler, coord, 0.0) or textureLoad. textureDimensions(chromaClipTexture) gives the clip's size (it is often not square).

Lyrics
With "lyrics" in uses a shader gets the current line of the song's lyrics, the line before it and the two after it, each as a row of text and the times its words are sung. When a line starts, every row moves up by one on the same frame (the current line becomes row 0, the next row 1, and so on), so a shader that eases rows from where they were to where they are, by position - lyricLines[1].x, animates the change. Between lines (an instrumental break) the current line stays the last one started and position is past its end. The words' times are on position's clock, which is the lyrics view's, so a word lights on the shader as it does in the app. A word of several timed syllables is one word, from its first syllable's start to its last one's end. Words can be laid out by the shader itself (one at a time, stacked, on a path): chromaLyric(vec2f(word.x + local.x, local.y), row) draws word word anywhere.

Everything lyrics (the lyric… fields, chromaLyricsTexture and the helpers) exists only in the module of a shader with "lyrics" in uses; using one without it is an error that says so. A shader without it is the same module apps from before lyrics compile, so they keep running it; a lyrics shader is only offered to apps that say they support it (B10).

The player keeps its title and controls below the cover: draw lyrics inside the cover's square (focus, focusRadius), or let the shader stand in for the cover.

An iPhone turned sideways shows the player too, with the cover beside its controls (Side by side) or over a strip along the bottom (Cinema). The controls can hide, and the cover then moves to the middle, fills the screen or goes; focus and focusRadius follow the cover over about 0.55 s, and with no cover they are (0.5, 0.5) and 0.7.

Params
Each manifest param becomes a field of the global params:

"params": [
  { "id": "speed", "label": "Speed", "type": "float", "min": 0, "max": 2, "default": 1, "step": 0.05 },
  { "id": "tint", "label": "Tint", "type": "color", "default": "#2f5bff" },
  { "id": "mirror", "label": "Mirror", "type": "toggle", "default": true }
]
let t = frame.time * params.speed;     // f32
let c = params.tint;                   // vec3f, sRGB 0..1
if (params.mirror > 0.5) { ... }       // toggle: 0 or 1
A choice picks one of a list; the shader gets the option's index as an **i32**, 0 for the first:

{ "id": "phosphor", "label": "Phosphor", "type": "choice", "options": ["Green", "Amber", "White"], "default": "Amber" }
switch params.phosphor {
    case 1: { tint = vec3f(1.0, 0.7, 0.2); }
    case 2: { tint = vec3f(0.9); }
    default: { tint = vec3f(0.2, 1.0, 0.4); }
}
The app shows it as a menu of the options, the editor as buttons or a list. default is an index or an option's label (stored as the index). A shader with a choice param runs only on apps that know choices: the stored manifest lists "choice" in uses by itself (B10), so don't write it.

float, toggle and choice take one slot, color three, 16 in all, in manifest order. chromaParam(i) reads slot i directly. With "params32" in uses there are 32 slots; such a shader runs only on apps that know params32 (B10), so list it only when 16 aren't enough.

A param may name a group: the editor and the app list params under their group's heading, in the order the groups first appear, after the params without one. Groups change nothing in the shader.

{ "id": "haze", "label": "Haze", "type": "float", "min": 0, "max": 1, "default": 0.3, "group": "Background" }
Touch
A shader listing "touch" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "touch" in uses a shader sees the fingers on the player: up to four at once in touches and touchTimes, the last tap in tap, and touchCount, touchDown, sinceTouch, pinch. Touches are watched, never taken: a tap on a button still presses the button, so a shader can light up where it was pressed. Positions are in the drawn area's uv and may lie outside 0..1 (a finger below the drawn area). A finger keeps its slot from down to up; after it lifts the slot stays with phase 3 for 1 s (its touchTimes.y counting), then empties. A tap is a touch that lifted within 0.3 s and 10 points of where it went down; taps within 0.35 s and 30 points of the one before count up tap.w.

To act on a tap or a press exactly once, use the counters: newTaps, newDowns and newUps are above 0 on the one frame that follows the event (the state pass and the main pass of that frame both see it), and tapCount, downCount, upCount count them all since the shader loaded. With "layout" too, tapElement, downElement and touchElements[i] say which element a finger went down on (the smallest one under it, so play rather than the controls' box), −1 for empty space: a tap on play can pause the music and leave your bubbles alone.

// Slot 0: x counts taps on empty space, y the time of the last one.
fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    if (slot == 0u && frame.newTaps > 0.0 && frame.tapElement < 0) { return vec4f(old.x + 1.0, frame.time, 0.0, 0.0); }
    return old;
}
// A ring spreading from each tap.
fn chroma(uv: vec2f) -> vec4f {
    let aspect = vec2f(frame.resolution.x / frame.resolution.y, 1.0);
    let r = length((uv - frame.tap.xy) * aspect);
    let ring = exp(-abs(r - frame.tap.z * 0.8) * 80.0) * exp(-frame.tap.z * 2.0);
    return vec4f(frame.color2.rgb * 0.3 + frame.color0.rgb * ring, 1.0);
}
Layout
A shader listing "layout" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "layout" in uses a shader knows where the player put its elements, in the drawn area's uv: a glow behind the play button, a halo round the cover, the scrubber drawn by the shader itself. Each element has a rect and a state; one this player doesn't have (or hides) has a zero rect and visible 0. An iPhone turned sideways has no queue button and can hide all its controls (everything but the cover and the lyrics card); Cinema has no shuffle, repeat or like.

CHROMA_ELEMENT_COVER
the cover's square (where it would be: a shader draws it); on: 1 while the cover is shown large (playing)
CHROMA_ELEMENT_TITLE
the title; on: 0
CHROMA_ELEMENT_ARTIST
the artist; on: 0
CHROMA_ELEMENT_CONTEXT
the header saying what it plays from; on: 0
CHROMA_ELEMENT_CLOSE
the close (collapse) button; on: 0
CHROMA_ELEMENT_MORE
the more (⋯) button; on: 0
CHROMA_ELEMENT_PROGRESS
the progress track; on: the progress shown 0..1, following a drag
CHROMA_ELEMENT_KNOB
the progress knob; on: 1 while dragged
CHROMA_ELEMENT_ELAPSED
the elapsed time label; on: 0
CHROMA_ELEMENT_REMAINING
the remaining time label; on: 0
CHROMA_ELEMENT_PLAY
play / pause; on: 1 while playing
CHROMA_ELEMENT_PREVIOUS
previous; on: 0
CHROMA_ELEMENT_NEXT
next; on: 0
CHROMA_ELEMENT_SHUFFLE
shuffle; on: 1 on (smart shuffle too)
CHROMA_ELEMENT_REPEAT
repeat; on: 0.5 repeating the list, 1 repeating the track
CHROMA_ELEMENT_LIKE
like / add; on: 1 when saved
CHROMA_ELEMENT_LYRICS
the lyrics button; on: 1 while lyrics are shown
CHROMA_ELEMENT_QUEUE
the queue button; on: 0
CHROMA_ELEMENT_DEVICES
the devices (Connect) button; on: 1 while playing on another device
CHROMA_ELEMENT_SHARE
share; on: 0
CHROMA_ELEMENT_CONTROLS
the box round previous, play / pause and next (and shuffle, repeat on their row); on: 0
CHROMA_ELEMENT_LYRICS_CARD
the lyrics card under the controls, as scrolled; on: 0
ids 22–31
free for later elements, zeros until then
**The cover's rect follows play and pause.** While paused the app shows the cover shrunk to 0.84 of its size (0.92 with Reduce Motion) about its centre, and elementRects[CHROMA_ELEMENT_COVER] is that smaller square; while playing it is the full one. The rect is the cover's target, not its animation: it changes in one frame when playback starts or pauses, while the cover on screen springs between the two over about 0.55 s (with a little overshoot). on follows the same switch, eased. focus and focusRadius come from the cover's band, not the cover, so they don't change on pause. For a size that doesn't jump, use the playing size: the paused rect grown by 1 / 0.84 about its centre when on is 0, or keep the largest side seen in a state slot (max(old.x, rect.z)), which a pause never lowers.

chromaElementSdf(uv, id, radius) is the element's rounded box as a distance; the sdf library's chromaRectSdf(uv, rect, radius) does the same for any rect in uv (a label's, part of an element, your own).

elementStates[id]: x visible 0..1 (the element's alpha on screen; 0 hidden), y pressed 0..1 (eased up over 0.05 s while a finger is on it, down over 0.25 s), z on (table, eased over 0.15 s but the progress), w seconds since it was last pressed (10000 never).

// A soft glow round the play button, brighter while pressed.
fn chroma(uv: vec2f) -> vec4f {
    let d = chromaElementSdf(uv, CHROMA_ELEMENT_PLAY, 0.1);
    let s = chromaElementState(CHROMA_ELEMENT_PLAY);
    let glow = exp(-max(d, 0.0) * 10.0) * s.x * (0.5 + 0.5 * s.y);
    return vec4f(frame.color2.rgb * 0.3 + frame.accent.rgb * glow, 1.0);
}
State
A shader listing "state" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "state" in uses a shader keeps 16 vec4f of memory from frame to frame, instead of keeping values in pixels of the previous frame. It defines

fn chromaUpdate(slot: u32, old: vec4f) -> vec4f
which the app runs once a frame for each slot 0..15 before drawing: old is the slot's value from the last frame (zeros when the shader loads), the return value is its new one. chroma reads the new values with chromaState(slot); inside chromaUpdate, chromaState reads last frame's values of any slot. Everything in frame and params is there as in chroma. Values are 32-bit floats; NaN and infinity become 0.

**Each slot's chromaUpdate runs on its own**, in parallel with the others: slot 3 can't see what slot 2 decides this frame, only what every slot held last frame. A decision several slots share (which slot a new bubble takes, whether a tap hit something) must therefore be worked out by each of them from the same inputs, last frame's state and this frame's frame, with the same code, so they all reach the same answer. Put it in a function every slot calls:

// The slot a new tap takes this frame: the first empty one of 0..7 (w 0), else the oldest; -1 without a new tap.
fn spawnSlot() -> i32 {
    if (frame.newTaps <= 0.0) { return -1; }
    var best = 0;
    for (var i = 0; i < 8; i++) {
        let s = chromaState(u32(i));
        if (s.w == 0.0) { return i; }
        if (s.z < chromaState(u32(best)).z) { best = i; }
    }
    return best;
}

fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    if (i32(slot) == spawnSlot()) { return vec4f(frame.tap.xy, frame.time, 1.0); }  // x, y, born, alive
    return old;
}
A decision that needs this frame's result of another slot takes a frame: slot 0 writes it, the others read it with chromaState(0u) next frame.

**The state pass doesn't see the main pass's var<private> values.** It runs before the main pass, as its own draw: a module-scope var<private> that chroma (or a function it calls) sets is back at its initial value (zero) inside chromaUpdate, with no error. Touch maths that sets, say, var<private> aspect in chroma and uses it in chromaUpdate then quietly works with 0. Work such values out in a function both call; params is the exception, read in each pass before your code runs.

// Wrong: `scale` is 0.0 in chromaUpdate.
var<private> scale: vec2f;
fn chroma(uv: vec2f) -> vec4f { scale = vec2f(frame.resolution.x / frame.resolution.y, 1.0); ... }

// Right: each pass computes it.
fn aspectScale() -> vec2f { return vec2f(frame.resolution.x / frame.resolution.y, 1.0); }
fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    let d = length((frame.tap.xy - old.xy) * aspectScale());
    ...
}
// Slot 0: an angle that speeds up with the bass and never jumps. Slot 1: beats counted.
fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    if (slot == 0u) { return vec4f(old.x + frame.deltaTime * (0.3 + 3.0 * frame.bass), 0.0, 0.0, 0.0); }
    if (slot == 1u && frame.beat > 0.99) { return old + vec4f(1.0, 0.0, 0.0, 0.0); }
    return old;
}

fn chroma(uv: vec2f) -> vec4f {
    let p = chromaPoint(uv);
    let arms = abs(sin(atan2(p.y, p.x) * 3.0 + chromaState(0u).x));
    return vec4f(mix(frame.color2.rgb, frame.color0.rgb, arms * exp(-length(p))), 1.0);
}
Smooth
A shader listing "smooth" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "smooth": tiltSmooth (needs "tilt" too), levelSmooth and bassSmooth, eased versions for things that should drift rather than jump.

Texts
A shader listing "texts" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "texts" in uses and a texts list in the manifest, the app draws up to 8 lines of text for the shader, in a font and weight of its choosing, and keeps them up to date: a template of literal text and placeholders.

"uses": ["texts"],
"texts": [
  { "id": "title", "template": "{title}", "font": "Fraunces", "size": 34, "weight": "bold", "maxWidth": 320 },
  { "id": "clock", "template": "> {elapsed} / {duration}", "font": "system-mono", "size": 14 }
]
id
required
as a param's id; labels.<id> is its slot in WGSL
template
required
1–200 characters, one line, no control characters or bidi overrides and isolates (U+202A–202E, U+2066–2069). Placeholders below; {{ and }} for braces
font
optional
system (default), system-rounded, system-serif, system-mono, or a family of the Workshop's font pack (Geist, Fraunces, JetBrains Mono, …, the same list lyrics shaders pick from). Always 1–64 letters, digits, spaces and . _ & + -, starting with a letter or digit
size
optional
points, 6–160 (17)
weight
optional
100–900 or ultralight, thin, light, regular (default), medium, semibold, bold, heavy, black
maxWidth
optional
points, 10–2000: longer text is cut with "…"
{title}
the track's (artists joined with ", ")
{artist}
the track's (artists joined with ", ")
{album}
the track's (artists joined with ", ")
{context}
what it plays from (the player's header)
{elapsed}
m:ss (h:mm:ss from an hour); remaining with a leading "-"
{remaining}
m:ss (h:mm:ss from an hour); remaining with a leading "-"
{duration}
m:ss (h:mm:ss from an hour); remaining with a leading "-"
{progress}
0–100, whole percent
{bpm}
the tempo rounded, empty while unknown
{key}
the strongest pitch class now, as C, C♯ … B
{lyricLine}
the current and the next lyrics line, empty without timed lyrics
{nextLyricLine}
the current and the next lyrics line, empty without timed lyrics
{time}
the phone's clock and date in its own format
{date}
the phone's clock and date in its own format
Draw one with chromaLabel(uv, labels.<id>, rect), which stretches it over rect; chromaLabelSize(slot) is its natural size in uv. Text is white with its coverage, premultiplied: colour it by multiplying.

chromaLabelChars(slot) is how many characters it shows now (an accented letter or an emoji is one, the "…" of a cut text too), and chromaLabelCharX(slot, i) where character i ends, 0..1 across the text's width, measured in its font, so effects that go character by character fit proportional type. chromaLabelTyped(uv, slot, rect, shown) is chromaLabel showing only the first shown characters, the next one fading in by the fraction: a typewriter.

let size = chromaLabelSize(labels.title);
let typed = chromaLabelTyped(uv, labels.title, vec4f(0.1, 0.5, size), frame.sinceTrackChange * 20.0);
The name labels is the contract's in a shader with texts: don't declare your own.

fn chroma(uv: vec2f) -> vec4f {
    let size = chromaLabelSize(labels.title);
    let text = chromaLabel(uv, labels.title, vec4f(0.5 - 0.5 * size.x, 0.2, size));
    return vec4f(mix(frame.color2.rgb * 0.3, frame.color0.rgb, text.a), 1.0);
}
Libraries
Libraries need no new app: a shader with libs runs wherever shaders run.

A manifest's libs puts the contract's WGSL libraries before the shader, so it doesn't carry its own copies. They are compiled with the shader, cost nothing when unused, don't count toward the size limit, and work on every app that runs shaders. A name is stored pinned to its version ("noise" becomes "noise@1"); a later version of a library is a new name, so a published shader always assembles to what it was tested with.

hash
chromaHash11(f32), chromaHash21(vec2f) -> f32, chromaHash22(vec2f) -> vec2f, chromaHash33(vec3f) -> vec3f, 0..1 from the input's exact value: fractional seeds work, equal inputs give equal outputs, inputs a hair apart unrelated ones; for one value per cell floor first, chromaHash21(floor(uv * 8.0)). chromaPcg(u32) -> u32 mixes a u32, chromaHashUnit(u32) -> f32 is 0..1 from one (a counter, an id), chromaHashBits(f32) -> u32 a float's bits with −0 as 0
noise
chromaPerlin(vec2f), chromaSimplex(vec2f) −1..1, chromaNoise3(vec3f) −1..1, chromaFbm(p, octaves) −1..1, chromaVoronoi(vec2f) -> vec4f (nearest distance, second distance, the cell's hash), chromaGradient2(cell) -> vec2f (the unit gradient Perlin and simplex use at a whole-number lattice cell)
hash
chromaPerlin(vec2f), chromaSimplex(vec2f) −1..1, chromaNoise3(vec3f) −1..1, chromaFbm(p, octaves) −1..1, chromaVoronoi(vec2f) -> vec4f (nearest distance, second distance, the cell's hash), chromaGradient2(cell) -> vec2f (the unit gradient Perlin and simplex use at a whole-number lattice cell)
sdf
chromaSdCircle, chromaSdBox, chromaSdRoundBox, chromaSdSegment, chromaSdRing, chromaSdTriangle, chromaSdHexagon, chromaSdStar, chromaRotate, chromaOpUnion, chromaOpSubtract, chromaOpIntersect, chromaOpSmoothUnion, chromaOpOutline, chromaFill(d, edge); chromaRectSdf(uv, rect, radius): a rect given in uv (x, y bottom left, width, height) as a rounded box, in chromaPoint's units so it is round on any screen
color
chromaToLinear, chromaToSrgb, chromaOklab, chromaFromOklab, chromaMixOklab(a, b, t), chromaHsv, chromaRgbToHsv, chromaPalette(t, a, b, c, d), chromaLuminance
ease
chromaEaseInQuad, …OutQuad, …InOutQuad, …InCubic, …OutCubic, …InOutCubic, …InOutSine, …OutExpo, …OutBack, …OutElastic, …OutBounce, chromaSmootherstep(low, high, x), chromaPulse(time, period, width)
digits
chromaDigit(p, digit) -> f32, chromaNumber(p, value, digits) -> f32: seven-segment digits as a signed distance, both in units of the cell's height (a cell CHROMA_DIGIT_WIDTH = 0.6 wide, 1 tall, so strokes are as thick across as up; digit 10 a minus, 11 a point; chromaNumber spans x 0..digits × 0.6). The stroke is CHROMA_DIGIT_STROKE (0.085 of the height, a regular text weight); chromaDigitStroke(p, digit, stroke) and chromaNumberStroke(p, value, digits, stroke) take another (0.14 bold). Fill with clamp(0.5 - d * cellPixels, 0.0, 1.0). Beside a label, a cell 0.64 × chromaLabelSize(slot).y tall matches its digits
// manifest: "libs": ["noise", "color"]
fn chroma(uv: vec2f) -> vec4f {
    let n = chromaFbm(chromaPoint(uv) * 2.0 + frame.time * 0.1, 5);
    return vec4f(chromaMixOklab(frame.color2.rgb, frame.color0.rgb, 0.5 + 0.5 * n), 1.0);
}
Device
With "device" in uses a shader learns what it is drawn on (safeArea, isTablet, aspectRatio, pixelsPerPoint, landscape), so a layout can change for an iPad or landscape without guessing from resolution. The web editor's preview can be switched to an iPhone or an iPad, upright or in landscape, and fills them in for that device. On an iPhone in landscape it also has the player's Layout (Side by side or Cinema) and a Controls hidden switch, with where the cover goes then (Centred, Fill screen, No artwork). With the controls hidden every element but the cover has a zero rect and visible 0. A shader with "device" runs only on apps that know it (B10).

Disc
A shader listing "disc" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "disc" in uses a shader gets the playing album's CD seen from above, as two square textures that lie over each other: its print (chromaDisc) and what the print is made of (chromaDiscMaterial). It can spin the disc, light its metal and let the background show through its plastic. There is always a disc once the cover is in: the album's own CD art when chroma.pw has it (discReal 1), otherwise one the app draws from the cover (discReal 0), so a shader needs no path of its own for an album without art. discReady eases to 1 when the playing track's disc is in.

Both are read with uv over the disc's square: (0.5, 0.5) is the middle of the hole and the disc reaches the square's edges. The print is premultiplied: nothing outside the disc and in the hole, about half there where the plastic is clear (the hub, the rim), so background * (1.0 - print.a) + print.rgb puts it on anything. The material says how much of a pixel is bare metal (x), how rough its surface is (y: 0 a mirror, 1 matt) and how much is clear plastic (z); what is left inside the disc, 1.0 - x - z, is printed ink. Light the metal and the plastic, leave the ink as it is.

// The CD spinning where the cover sits, a sheen sweeping over its bare metal.
fn chroma(uv: vec2f) -> vec4f {
    let p = chromaPoint(uv) / frame.focusRadius;                  // the disc's radius is 1
    let turn = frame.time * 0.5;
    let q = vec2f(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn)) * 0.5 + 0.5;
    let print = chromaDisc(q);
    let made = chromaDiscMaterial(q);
    let back = frame.color2.rgb * 0.4;
    let sheen = pow(abs(cos(atan2(p.y, p.x) - 0.6)), mix(48.0, 4.0, made.y)) * made.x;
    return vec4f(mix(back, back * (1.0 - print.a) + print.rgb + sheen * 0.6, frame.discReady), 1.0);
}
Logo
A shader listing "logo" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "logo" in uses a shader gets the logo of the track's first artist. An artist without a logo gets their name drawn there as white text instead, so there is always a mark and the shader has one path; logoReal says which it is (1 a logo, 0 the name). logoReady eases to 1 when the playing track's mark is in.

A logo has no size of its own and must not be stretched, so it is read the way a text row is, in its own box: chromaLogo(p) with p.x from 0 to frame.logoAspect and p.y from 0 to 1. The box is in square units, so it can be scaled, turned or bent in chromaPoint's space without the screen's shape squeezing it. chromaLogoFit(uv, rect) is the usual case done for you: the mark as large as fits a rect given in uv, centred in it (with "layout", chromaLogoFit(uv, chromaElement(CHROMA_ELEMENT_ARTIST)) puts it where the artist's name is).

The result is premultiplied, like a label's. The name is white, and so are most one-colour logos: multiply to colour them. A logo with colours or a backdrop of its own comes as it is, so tint only what is safe to:

fn chroma(uv: vec2f) -> vec4f {
    let mark = chromaLogoFit(uv, vec4f(0.1, 0.72, 0.8, 0.18)) * frame.logoReady;
    let tint = mix(frame.color0.rgb, vec3f(1.0), frame.logoReal);        // the name in the cover's colour
    return vec4f(frame.color2.rgb * 0.3 * (1.0 - mark.a) + mark.rgb * tint, 1.0);
}
Photo
A shader listing "photo" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "photo" in uses a shader gets a photo of the track's first artist: square, read with chromaPhoto(uv) like the cover, and with mipmaps, so chromaPhotoBlur(uv, blur) gives it out of focus (Mips below says how blur runs). photoReady eases to 1 when the playing artist's photo is in. Not every artist has one, and it can take a moment to come: until then the texture is the cover's grey, so cross from the cover, mix(chromaCover(uv), chromaPhoto(uv), frame.photoReady).

Mips
A shader listing "mips" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "mips" in uses the cover texture has mipmaps and chromaCoverBlur(uv, blur) reads them: blur 0 is the sharp cover, 1 the whole cover as one colour, and every eighth between halves the detail left (the photo, a size larger, does so every ninth). It costs one texture read whatever the blur, where a blur of your own costs one per tap. At a strong blur the cover's few remaining pixels show as soft squares; a few reads at small offsets round the point smooth them.

For a level of your own, textureSampleLevel(chromaCoverTexture, chromaSampler, vec2f(uv.x, 1.0 - uv.y), level): level 0 is the cover's 256 px, 8 its last, and the sampler mixes the two levels a fraction lies between. Without "mips" the cover has the one level, and every level reads it.

Beat phase
A shader listing "phase" needs Chroma 1.1.0 beta 4 or later: older apps don't list it.

With "phase" in uses a shader gets the song's beat as a clock: beatPhase is 0 on the beat and rises to 1 just before the next one. Where beat flashes once a beat has been heard, beatPhase knows when the next one comes, so motion can arrive on the beat instead of setting off at it: exp(-6.0 * frame.beatPhase) is a pulse, sin(CHROMA_TAU * frame.beatPhase) a swing, frame.beatPhase * frame.beatPhase a wind-up.

It is found by listening to the song, as bpm is, a few seconds after a track starts, and it counts the beat bpm reports (which can be half or double the one you would tap). beatConfidence says how firmly it holds: near 1 on a steady beat, low on loose or beatless music, 0 while bpm is 0, when beatPhase is 0 too. Blend with it rather than trust the phase blindly:

let pulse = mix(frame.beat, exp(-6.0 * frame.beatPhase), frame.beatConfidence);
The phase runs evenly between corrections and bends gently to stay on the beat; when the song's beat moves (a new section, a seek) it jumps to the new one. To count beats on it, keep the last phase with "state": a beat passed when the phase fell.

// Slot 0: x last frame's phase, y the beats counted.
fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    if (slot == 0u) { return vec4f(frame.beatPhase, old.y + select(0.0, 1.0, frame.beatPhase < old.x - 0.5), 0.0, 0.0); }
    return old;
}
Images
A shader listing "images" needs Chroma 1.2.0 alpha 4 or later: older apps don't list it.

With "images" in uses a shader draws pictures uploaded with it in the editor: a room to sit in, a sprite sheet, a texture to tile, a colour lookup. Up to four (two in a tab bar shader), each listed in the manifest's images and read by its id:

"uses": ["images"],
"images": [
  { "id": "room", "file": "room.webp", "mips": true },
  { "id": "cat", "file": "cat.webp", "filter": "nearest", "frames": [4, 2] }
]
id
required
as a param's id: images.<id> is the image's slot (0..3, its place in the list) in WGSL
file
required
one of the draft's uploaded files: ^[A-Za-z0-9][A-Za-z0-9._-]{0,47}\.webp$, each listed once. An upload is stored as WebP, so cat.png becomes cat.webp
filter
optional
"linear" (default): blended between texels; "nearest": exact texels, for pixel art, lookups and masks
frames
optional
[columns, rows] of a sprite sheet, each 1–64, 64 cells at most; they must divide the image's width and height. Default [1, 1]
mips
optional
true: the image gets its full mip chain, for chromaImageBlur and levels of your own. "linear" images only
slot, hash, width, height, bytes
the server's
written from the uploaded file when the draft is saved (hash the sha256 of the stored WebP); a value an author writes is replaced
fn chroma(uv: vec2f) -> vec4f {
    // The room behind everything, a blurred copy filling the screen, the sharp one fitted into the upper half.
    let back = chromaImageBlur(images.room, uv, 0.6).rgb * 0.4;
    let room = chromaImageFit(images.room, uv, vec4f(0.05, 0.5, 0.9, 0.45));
    var colour = back * (1.0 - room.a) + room.rgb;
    // The cat's sheet: one cell's pixels over a box in chromaPoint units, a new cell eight times a second.
    let cell = chromaImageSize(images.cat) / chromaImageFrames(images.cat);
    let p = (chromaPoint(uv) - vec2f(-0.3, -0.7)) / vec2f(0.6, 0.6 * cell.y / cell.x);
    let cat = chromaSprite(images.cat, i32(frame.time * 8.0), p);
    colour = colour * (1.0 - cat.a) + cat.rgb;
    return vec4f(mix(frame.color2.rgb * 0.3, colour, frame.imagesReady), 1.0);
}
**Coordinates.** uv is 0..1 over the image (or the cell), (0, 0) its bottom left, y up as everywhere in Part A; the helpers flip to the texture's rows. Outside 0..1 chromaImage and chromaSprite give 0; chromaImageTile repeats, exactly (by whole texels, no seam) for both filters. chromaImageFit keeps the image's own shape in a rect of the screen, as chromaLogoFit does.
**Colour.** Every image is sRGB-encoded and premultiplied, as the other pictures are: colour * (1.0 - img.a) + img.rgb lays it over anything. Premultiplying changes the colour under any alpha below 1, so keep lookups, masks and other data opaque.
**Sprites.** Cells run left to right from the sheet's top left, then row by row; index wraps both ways. A "linear" cell is read at least half a texel inside its edge, so its neighbour never bleeds in; a "nearest" one is its exact texels.
**Loading.** imageReady[images.<id>] eases to 1 over about 0.4 s once that image is in, and imagesReady is the lowest of them. Until then the image reads 0 everywhere, but chromaImageSize and chromaImageFrames already hold the manifest's numbers, so a layout made from them doesn't jump. A shader a phone can't get an image for (a missing or damaged file) keeps running with that slot at 0.
**Mipmaps.** With "mips": true a "linear" image has its chain and chromaImageBlur(i, uv, blur) reads it as chromaCoverBlur reads the cover's; for a level of your own, textureSampleLevel(chromaImage0Texture, chromaSampler, vec2f(uv.x, 1.0 - uv.y), level) (the slot's texture). Without it every level reads the image.
**Limits.** Each side 2–2048 px; at most 4 194 304 pixels (4 Mpx, width × height summed) and 2 MB stored in all; a tab bar shader at most 2 images and 1 Mpx. Uploads are PNG, JPEG or WebP of one frame up to 5 MB (no GIF, APNG, animated WebP or HEIC), never resized: one over 2048 px is refused with its size. The site turns them right side up (EXIF), into sRGB and WebP with no metadata: lossless from PNG and lossless WebP, quality 90 from JPEG and lossy WebP. A draft keeps up to 8 uploaded files; only the listed ones are published.
**Names.** With "images", images is the contract's (declaring your own is an error, as labels is with "texts"). The image helpers, fields and textures exist only with the use; using one without it is an error that says so.
**Where they draw.** In the player, the tab bar and the editor's previews. Album looks, the Web Player and other places that show a shader without its draft's files can't take one with images.
HDR
With "hdr" in uses a shader may go brighter than white where the screen can (an iPhone's OLED, an XDR display): values over 1 are shown on sRGB's curve carried on past 1 (extended sRGB), clamped to frame.headroom, which is how many times brighter than white the screen shows right now in linear light, at most 4. It changes with the screen's brightness: large in a dim room, near 1 at full brightness or in sunlight, and 1 on a screen without HDR, where the shader looks as it would without the use. White text and controls over the shader stay at white. The listener can switch HDR off for one shader (the HDR switch at the end of its Adjust sheet, on by default); the shader is then given headroom 1 as well, so draw something worth looking at there too.

The easy way is to work in linear light (1 = white, 3 = three times as bright) and hand the result to

chromaHDR(light: vec3f)
vec3f
linear light to what chroma returns: up to white as it is, above it eased into headroom (1 + room·(1 − e^(−(x−1)/room)), room = headroom − 1) instead of clipped, so a highlight keeps its shape on any screen and settles at white without HDR
Use it for light, not for surfaces: a flare, a filament, a spark, a sun. A field brighter than white dazzles in the dark, drains the battery and makes the white UI over it look grey, and light that flashes brighter than white is harder on the eyes than any flash under it. The editor's preview measures both at a headroom of 4 and warns when about 15 % of the picture or more is brighter than white, or when that light flashes several times a second; the Workshop's review turns such a shader down. A shader with "hdr" runs only on apps that know it (B10). A tab bar shader can list it too, with a headroom of at most 2 (C6).

Manifest
contract
required
1
name
required
1–40 characters
description
optional
up to 200 characters
fps
optional
30, 60 (default) or 120: the most frames a second worth drawing
scale
optional
0.25–1, default 0.6: the drawn area's side as a share of the screen's pixels
uses
optional
any of "clip", "tilt", "previous", "text", "lyrics", "device", "params32", "touch", "layout", "state", "smooth", "texts", "disc", "logo", "photo", "mips", "phase", "images", "hdr" (and "choice", which the stored manifest gets by itself for a choice param). The app decodes the animated artwork, reads motion, keeps the previous frame, renders the text, loads and lays out the lyrics, or fetches the disc, the logo and the photo only when listed, so list only what is read. "device" gives the device fields, "params32" 32 param slots instead of 16; the others from "touch" on have their sections above. Every use after "text" runs only on apps that know it (B10)
needsLyrics
optional
true: the shader is about the lyrics, so shuffle and automatic picks pass it over for a song without timed lyrics (it can still be picked by hand). Ignored by apps before it
libs
optional
library names, each once, optionally @version (Libraries above). Stored pinned
texts
optional
up to 8 texts (Texts above); needs "texts" in uses, and "texts" needs it
images
optional
up to 4 images (Images above); needs "images" in uses, and "images" needs it
params
optional
as above. id: a lowercase letter then letters and digits, ≤ 32, unique, not a WGSL keyword. label 1–32 characters. Optional group 1–32 characters. float: min < max, default within, optional step > 0. toggle: default true/false. color: default "#rrggbb". choice: options 2–16 distinct labels of 1–24 characters without control characters or bidi overrides and isolates, default an index or one of them. Nothing else
Unknown fields are rejected.

Rules
At most 128 KB (UTF-8) of the shader's own source; libraries don't count.
At most 16384 bytes (MANIFEST_BYTES) of manifest, both as written and as validateManifest returns it, measured as Postgres prints jsonb (jsonbBytes: ": " and ", " separators, numbers in plain decimal), which is what the database's check measures.
The contract owns the entry points and resources: no @vertex, @fragment, @compute, @group, @binding, @builtin, @location, @interpolate, @invariant, @workgroup_size, @id, @blend_src; no override; no enable, requires or diagnostic directives (@diagnostic(...) on a function is fine); module-scope variables are var<private> only.
Reserved at module scope: frame, params, and names starting chroma or Chroma followed by an uppercase letter, digit or _, or CHROMA_ (chromatic is fine); labels with "texts" and images with "images". Locals may shadow anything.
WGSL's reserved words can't name anything, anywhere: from, active, layout, filter, target, type, mod, self, new, match, set, get, … (the full list is WGSL_RESERVED in assemble.mjs).
Don't declare a WGSL built-in's name at module scope (fn mix, const vec2f): it would change the helpers too.
textureSample and textureSampleBias are rejected: use textureSampleLevel(..., 0.0), or a level of your own on a texture with mipmaps.
Keep array indices and textureLoad coordinates in range. Out of range, a read gives 0 on the phone and may clamp to the edge in browsers; rely on neither.
dpdx, dpdy, fwidth (and their variants) must sit in uniform control flow. Browsers enforce this; the server's naga does not, so the editor's own compile is the check that counts.
WGSL is stricter than GLSL/MSL: smoothstep(low, high, x) needs low < high (write 1.0 - smoothstep(a, b, x) for a falling edge); max(v, 0.0) needs max(v, vec2f(0.0)); loop variables are var.
Cost: the app lowers a shader's frame rate until its GPU time stays under 40 % of the frame interval, draws it once at 0.7 of its scale when it averages over 40 ms of GPU a frame, and sets it aside when it faults the GPU or the GPU stops it for taking too long a frame. Loops are bounded by the compiler; an endless one hangs the GPU and gets the shader set aside. The editor's preview shows the GPU time a frame takes in this browser; a phone's GPU is often several times slower than a computer's. The app keeps the last GPU time, error and slowdown of each shader on its page.
The previous frame is kept at 16-bit float, so slow fades reach 0. For values kept between frames use "state", not pixels of the previous frame.
When the GPU stops a shader
The app keeps, for each shader, the GPU time its frames took and why it last stopped, and shows them on the shader's page in the app in plain words (the editor's preview says the same of this browser's GPU):

frame.Too slow
budget · it averaged over the app's budget, so the app drew it smaller, then set it aside
the cost map below; fewer loop steps, fewer texture reads, a lower scale
frame.Timed out
timeout · one frame ran so long the GPU stopped it
a loop that runs far longer than meant, often on the first frame or for one input
frame.Bad memory read
fault · the GPU read outside what it was given
array indices and textureLoad coordinates out of range
frame.Out of memory
memory · the phone was short of GPU memory
a high scale on a large screen, large images, or many apps open
frame.Not allowed to draw
revoked · the system took the GPU from the app (it went to the background mid-frame)
nothing in the shader: try it again
frame.The app quit while drawing
crashed · the app ended while this shader drew and could say nothing then; it tells the next time it opens
as Timed out and Out of memory: on older phones a frame that hangs the GPU or a shader that needs too much memory ends the whole app
frame.Other
other · a GPU error without a clearer cause
try it again; report it if it repeats
With it come which pass stopped (the main pass or chromaUpdate), the last frames' GPU times, the scale and frame rate it ran at, the phone model and how warm it was. The phone can't say which line was at fault. Before Too slow the editor warns **near the limit**: the running mean past 75 % of the budget (30 ms a frame in the player, 6 ms in the tab bar), or a single frame over 250 ms. To tell too slow from faulty, run it again at a smaller scale (the editor's Retry at 50 %): a shader that then runs is too slow for that phone; one that stops at any size has an out-of-range read or a loop that doesn't end.

The codes are what hosts and the shader debugger send (plus-contract.md in the workspace, "Shader debugger"). The app takes them from Metal's MTLCommandBufferError: timeout from Timeout; fault from PageFault, InvalidResource and StackOverflow; memory from OutOfMemory and Memoryless; revoked from AccessRevoked and NotPermitted; other from any other code; budget from its own budget; crashed from its own marker after a relaunch. code beside it is Metal's number.

Finding the slow part
The editor's **cost map** times the shader one region of the screen at a time and shades the preview by what each region costs, so an expensive effect in one place stands out. It needs a browser that can time the GPU (Chrome or Edge); the numbers are this computer's, and a phone is several times slower, but the shape holds.

Example
// A ring that breathes with the bass, tinted by the cover.
fn chroma(uv: vec2f) -> vec4f {
    let p = chromaPoint(uv);
    let ring = abs(length(p) - frame.focusRadius * (0.8 + 0.3 * frame.bass));
    let glow = exp(-ring * 18.0 * params.sharpness);
    let colour = mix(frame.color2.rgb * 0.2, frame.color0.rgb, glow);
    return vec4f(colour + chromaPrevious(uv).rgb * 0.85 * frame.playing, 1.0);
}
{ "contract": 1, "name": "Breath", "fps": 60, "scale": 0.5, "uses": ["previous"],
  "params": [{ "id": "sharpness", "label": "Sharpness", "type": "float", "min": 0.5, "max": 3, "default": 1 }] }
Part C: tab bar shaders
A tab bar shader draws in the redesign's own Liquid Glass tab bar: under its glass, on it, or over everything. It is contract 1 with "kind": "bar" in the manifest: the same prelude, helpers, bindings, libraries, params, state, naga options and MSL as Parts A and B, with the differences below. Plus only.

C1. The functions
fn behind(uv: vec2f) -> vec4f   // under the glass: every glass piece bends and blurs it
fn glass(uv: vec2f) -> vec4f    // on the glass pieces, under the glyphs, the capsule's text and buttons
fn front(uv: vec2f) -> vec4f    // over everything, the glyphs and the page included
Define one, two or all three; the manifest's layers lists exactly the ones defined. A bar shader doesn't define chroma: the contract generates it ("a tab bar shader writes behind, glass or front").
Each returns **premultiplied** display (sRGB-encoded) values. Alpha is real coverage: vec4f(0.0, 0.0, 0.0, 0.8) darkens what is under it, vec4f(glow, 0.0) adds light, vec4f(c * a, a) lays colour c over it at a. Every channel is clamped to 0..1 and NaN becomes 0. Hosts composite with one, one-minus-source-alpha.
All three run on the same frame with the same frame, params and state. frame.barLayer says which one is running (CHROMA_BAR_LAYER_BEHIND 0, _GLASS 1, _FRONT 2), for helpers the layers share.
chromaUpdate (with "state") runs once a frame, before the first layer; there frame.barLayer is the first listed layer's.
C2. Coordinates
The **canvas** is one rectangle for all three layers: the bar host's full width, from the bar's top (the highest piece of its Expanded and Contracted layouts, the capsule included when it shows) minus overflow points, down to the host's bottom (the screen's edge, under the home indicator). It changes only with the bar's layout, a track appearing or going, the size or the orientation, never during a contraction.
uv is Part A's: 0..1 over the canvas, (0, 0) bottom left, y up. frame.resolution is a layer's pixels (the three are the same size).
**Bar points**: the canvas's points, origin bottom left, y up. chromaBarPoint(uv) turns uv into them, chromaBarUv(p) back. frame.barCanvas.xy is the canvas in points, .z the overflow, .w pixels per point as drawn (the screen's scale times scale); chromaBarPixel() is one drawn pixel in points.
focus is the capsule's centre in uv when the capsule shows, else the lit tab's, else the canvas's centre; focusRadius half the capsule's height in chromaPoint units (0.3 without a capsule). chromaPoint keeps its meaning (1 = half the canvas's shorter side, its height).
C3. Elements
The bar's pieces are elements as in Part A's Layout: elementRects[id] (uv: x, y of the bottom left corner, width, height) and elementStates[id] (visible 0..1, pressed 0..1 eased, on 0..1, seconds since pressed), every frame from what is on screen, so they follow the contraction's springs, the press lens and the bubble. A bar shader always has them ("layout" is implied). Radii in points: chromaBarRadius(id). A missing element has a zero rect, visible 0 and radius 0.

0
CAPSULE
the mini player's glass; on 1 while the track plays
1
COVER
the capsule's cover; on 0
2
TITLE
the title; on 0
3
ARTIST
the artist line (under the title or inline); on 0
4
PROGRESS
the progress line; on the progress 0..1
5
PLAY
play / pause; on 1 playing
6
PREVIOUS
previous; on 0
7
NEXT
next; on 0
8
LIKE
like; on 1 saved
9
LYRICS
lyrics; on 0
10
QUEUE
queue; on 0
11
DEVICES
devices; on 1 playing on another device
12
SHUFFLE
shuffle; on 1 on
13
REPEAT
repeat; on 0.5 the list, 1 the track
14
INFO
the info button; on 0
15
free
16–21
ISLAND0 + i
island i in row order; on 1 while it holds the lit tab
22–27
TAB0 + i
tab i shown, in row order across the islands; on 1 lit
28
LIT
the lit tab's box (a copy of its TAB); on 1
29
BUBBLE
the selection bubble as it springs between tabs; visible while shown
30
LENS
the press lens while a finger is on the tabs; visible its materialisation 0..1
31
free
Only the capsule's parts the user set are there; a part the bar dropped for room is missing, and a glass piece that dematerialised has visible 0. chromaBarTab(i) and chromaBarIsland(i) give the ids, -1 past the ones shown; frame.barInfo counts them. Ids never change meaning: new elements take 15, 31, then a rect array in the bar block's reserved tail behind a new use. The player's CHROMA_ELEMENT_* names are not in a bar module.

Part A's element helpers work unchanged (chromaElement, chromaElementState, chromaInside, chromaElementUv, chromaElementSdf in chromaPoint units), and so do the touch fields that name elements.

C4. Helpers
chromaBarPoint(uv)
vec2f
uv ↔ bar points
chromaBarUv(p)
vec2f
uv ↔ bar points
chromaBarPixel()
f32
one drawn pixel in points
chromaBarRect(id)
vec4f
the element's rect in points: x, y of the bottom left, width, height
chromaBarRadius(id)
f32
its corner radius in points
chromaBarSdf(uv, id)
f32
signed distance in points to its rounded rect with its own radius, negative inside; 10000 when missing
chromaBarCoverage(uv, id)
f32
0..1 inside it, anti-aliased over one drawn pixel
chromaBarTab(i: i32)
i32
the element id of tab i, island i; -1 past the ones shown
chromaBarIsland(i: i32)
i32
the element id of tab i, island i; -1 past the ones shown
CHROMA_BAR_*
the ids above, CHROMA_BAR_TABS and CHROMA_BAR_ISLANDS (6 each), CHROMA_BAR_LAYER_*
// The pieces of glass as one shape: a glow under them that spills a little onto the page.
fn behind(uv: vec2f) -> vec4f {
    var d = chromaBarSdf(uv, CHROMA_BAR_CAPSULE);
    for (var i = 0; i < CHROMA_BAR_ISLANDS; i++) {
        let id = chromaBarIsland(i);
        if (id < 0) { break; }
        d = min(d, chromaBarSdf(uv, id));
    }
    let glow = select(exp(-d / 8.0), 1.0, d < 0.0) * (0.4 + 0.6 * frame.level);
    return vec4f(frame.color0.rgb * glow, 0.4 * glow);
}
C5. Inputs: the bar block
In a bar module ChromaFrame's bytes 304..1919, which hold the lyrics in a player's, hold the bar (a bar shader can't list "lyrics"). The rest of the frame is the player's, the images block included.

frame.304
barLayer · i32
0 behind, 1 glass, 2 front: the function this draw runs
frame.308
barContracted · f32
0 Expanded … 1 Contracted, as drawn (the capsule between its two layouts), clamped
frame.312
barHandOff · f32
0 the capsule at rest … 1 the player fully open over it, following the open and close, scrubbed by a drag
frame.316
barShown · f32
1 in place, 0 slid away under a page or the keyboard, on the slide's curve
frame.320
barCanvas · vec4f
the canvas's width and height in points, the overflow in points, pixels per point as drawn
frame.336
barRect · vec4f
every piece shown as one box, in points
frame.352
barTab · vec4f
from tab, to tab (row order, -1 none), seconds since the change (10000 never), changes so far
frame.368
barPress · vec4f
the element last pressed (-1 none), seconds since, presses so far, 1 while held
frame.384
barMorph · vec4f
contraction target 0 or 1, seconds since it changed (10000 never), changes so far, 0
frame.400
barInfo · vec4f
tabs shown, islands shown, the lit tab (row order, -1 none), 1 with a track
frame.416
barTrack · vec4f
seconds since play or pause (10000 never), play/pause flips so far, liked 0 or 1, 0
frame.432
barRadii · array<vec4f, 8>
element i's radius in points at [i / 4][i % 4]; read with chromaBarRadius
frame.560
barReserved · array<vec4f, 85>
zeros
Counters count from the shader's load and never reset (as tapCount), so chromaUpdate acts once per event by comparing one with what a state slot saw:

// Slot 0 keeps the tab changes seen: x the count, y when the last one came.
fn chromaUpdate(slot: u32, old: vec4f) -> vec4f {
    if (slot == 0u && frame.barTab.w > old.x) { return vec4f(frame.barTab.w, frame.time, 0.0, 0.0); }
    return old;
}
A tab change is counted when the bar picks a tab (a tap, a scrub's lift, Spotify switching it). At load barTab is (-1, the lit tab, 10000, 0): nothing has changed yet. A track change is Part A's sinceTrackChange.

A bar module declares the struct to 3584 bytes whatever its uses: the bar block in place of the lyrics fields, then the device, paramSlotsMore, touch/layout/smooth/texts and disc..phase fields as Part B has them (the texts and disc, logo and photo fields read 0); with "images" the images block too, to 3616. Hosts pass the whole 3616. Otherwise only helpers and bindings follow uses.

C6. Inputs from Parts A and B
level
as the player's, from the same tap
bass
as the player's, from the same tap
mid
as the player's, from the same tap
treble
as the player's, from the same tap
beat
as the player's, from the same tap
beatCount
as the player's, from the same tap
bpm
as the player's, from the same tap
energy
as the player's, from the same tap
brightness
as the player's, from the same tap
key
as the player's, from the same tap
motion
as the player's, from the same tap
position
as the player's
duration
as the player's
progress
as the player's
playing
as the player's
sinceTrackChange
as the player's
trackSeed
as the player's
color0..2
from the capsule's cover
accent
from the capsule's cover
chromaCover
from the capsule's cover
time
as the player's; resolution is one layer's
deltaTime
as the player's; resolution is one layer's
frameIndex
as the player's; resolution is one layer's
resolution
as the player's; resolution is one layer's
params
as the player's
"params32"
as the player's
"tilt"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"smooth"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"state"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"previous"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"phase"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"mips"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"device"
as the player's. "previous" keeps frames **per layer**: chromaPrevious in front reads front's last frame
"touch"
in canvas uv: every finger inside the canvas, over the page under the overflow too, only watched (C7)
"layout"
always on; the manifest needn't list it (the stored one does)
libs
as the player's
"images"
as the player's, at most 2 images and 1 Mpx in all (IMAGE_LIMITS_BAR); the canvas is small and always on screen
"hdr"
as the player's (Part A, HDR), with headroom at most 2: the bar is on every page, and a bar much brighter than white would outshine the page. Every layer may pass white; premultiplied, so light added with alpha 0 (vec4f(chromaHDR(light), 0.0)) is the usual way. The listener's HDR switch is on the shader's Adjust sheet, as in the player
A bar manifest can't list "clip", "text", "texts", "lyrics", "disc", "logo" or "photo" (refused with a sentence naming them): the bar has no room or reason for them, and the lyrics block holds the bar.

C7. Touches
Part A's touch, with the canvas as the drawn area. The app only watches touches after the window delivered them, so **a shader never takes a touch**: taps reach the tabs, the capsule and the page under the overflow as if the shader weren't there. A finger's element (touchElements, downElement, tapElement) is the smallest element under it that a finger can press (the play button rather than the capsule; never LIT, BUBBLE or LENS).

C8. Manifest
Part A's manifest, plus:

kind
required
"bar" (absent: a player shader)
layers
required
1 to 3 of "behind", "glass", "front", each once, in any order; exactly the functions defined
overflow
optional
whole points 0 to 120, default 24: how far above the bar's top the canvas reaches
idle
optional
0 (default), 10 or 30: frames a second while paused or nothing plays, after a 2.5 s tail; 0 keeps the last frame
fps
optional
30 or 60 (default 60); 120 is refused
scale
optional
0.25 to 1, default 0.5
needsLyrics and texts are refused. layers, overflow, idle and "bar" in uses are refused in a player manifest.

C9. Limits and when a shader is set aside
Source 128 KB and manifest 16 KB, as Part A. Images: 2 and 1 Mpx in all (2 MB stored), where a player shader has 4 and 4 Mpx.
The GPU budget is the frame's time for all layers together. The engine lowers 60 to 30 fps when the mean passes 15 % of the frame interval, then draws at 0.7 of scale when it passes 6 ms, and sets the shader aside when it still averages over 8 ms, faults the GPU or is stopped for a long frame (the player's: 40 % and 40 ms). Set aside, the bar draws no shader and the Tab bar page says why under the pick.
Heat: as the player's (slowed when fair, stopped when serious).
C10. Behaviour
playing
draws at fps for 3 s after a touch, a tab pick, a press or a piece moving, at most 30 frames a second otherwise
paused, or no track
draws on for 2.5 s (so playing eases down and what the last beats started runs out), then at idle (0: keeps its frame); a touch on the canvas wakes it for 3 s, a tab pick or a press for 2.5 s
Reduce Motion
draws until its first frame is ready, then keeps it; draws one frame on a track change
Low Power Mode
hidden, nothing drawn
the bar slid away (a page that hides it, the keyboard)
stops drawing; the layers move with the pieces and fade on the slide's curve; barShown follows
the player opening from the capsule
draws on with barHandOff rising and the capsule's elements at visible 0; stops while the player is held open; resumes on the close's first frame
contraction
draws through it; the elements follow the springs; barContracted and barMorph say where it is
Shrink when scrolling off
barContracted stays 0
landscape (compact height)
the bar's one-row layout; the canvas follows it
iPad, an unfolded Duo, Chroma's own tab bar off
no shader
the app in the background
stopped
C11. Versioning
Contract 1 still: "contract": 1 with "kind": "bar". The bar block grows only into barReserved; a field added later reads 0 on older apps, and a shader that needs it lists a new use (B10 keeps it from them). Element ids never change. Anything else is a new contract.