The functions
fn lyric(p: vec2f) -> vec4f          // required: every pixel of every line in sight
fn background(p: vec2f) -> vec4f     // optional: every pixel of the view, behind all the lines
lyric runs once per pixel of each line's quad, with line holding that line. p is the pixel's centre in the line's own box, in **line points** (below). background runs once per pixel of the whole view, before any line, with p in **view points**; line is all zeros there and the line helpers return 0.

Both return **premultiplied** display (sRGB-encoded) values: rgb already multiplied by a. rgb above a is light added without covering (vec4f(glow, 0.0) adds a glow). Each channel is clamped to 0..1, NaN becomes 0. The host multiplies what lyric returns by line.fade and what background returns by frame.fade, then blends it over what is there (one, one minus source alpha). The signatures must be exactly these.

Everything else is ordinary WGSL: helper functions, struct, alias, const, var<private>.

How lines are drawn
The host keeps the lines of the song stacked the way Apple Music does: the line being sung rests at frame.anchor, the others above and below it, smaller and dimmer, gliding up as the song goes on, the lines below following a beat later. Each line in sight is one quad: its box plus pad on every side, placed and scaled by the host. A line's box holds all its rows: the lyrics, then (when shown) their pronunciation, the translation, and the backing vocals. For each line the host makes three textures once, off the main thread:

**glyphs**: the letters as coverage, two blurs and a distance field;
**words**: for every texel, which word owns it;
**line data**: every word's span and times and every row's place.
A frame draws, in order: the line map (only with "lineMap"), the background (when the shader has one), then the lines, farthest from the anchor first, so nearer lines lie over the pads of farther ones.

Coordinates
Everything is in points (iOS points, CSS pixels), y down.

line points
lyric's p: (0, 0) is the box's top left, x right, y down. The box is line.size: the lyrics column's width by its rows' height. The pad lies at negative coordinates and past line.size. The textures cover line.texRect
view points
background's p and chromaViewPoint(): (0, 0) the view's top left, frame.viewSize its bottom right
ems
line.em (line points) and frame.em (view points) are the lyrics' font size. Size effects in ems, 0.1 * line.em, and they look the same at any text size
chromaToView(p)
line points ↔ view points: v = line.rect.xy + p * line.scale
chromaFromView(v)
line points ↔ view points: v = line.rect.xy + p * line.scale
chromaPixel()
one device pixel in the running function's points, for smooth edges
The box, the pad and the quad
          line.texRect (the quad and the textures)
   ┌────────────────────────────────────────────────┐
   │                pad (layout.pad ems)            │
   │    ┌──────────────────────────────────────┐    │
   │    │ (0,0)  Every window burning          │    │  row 0  lyrics
   │    │            gold                      │    │  row 1  lyrics
   │    │        (every window)                │    │  row 2  backing
   │    └──────────────────────────────line.size┘   │
   │                                                │
   └────────────────────────────────────────────────┘
The box is as wide as the lyrics column, so alignment (left, centre, right, a duet's far side) is where the rows sit in it. The textures cover the rows' glyph extent plus the pad, not the whole column, so a short line costs little: line.texRect is that area in line points, and outside it the glyph helpers return 0 and nothing is drawn. The pad is the manifest's layout.pad (0.25 to 2 ems, default 1): the room glows, flames, shadows, extrusion and displacement have to draw in. Ask for what you use; it costs fill and memory. The small blur reaches about 0.15 em and the large one about 0.45 em past the letters, and the distance field 0.25 em.

Inputs: line.<name>
One per line drawn, the same for every pixel of it. "Seconds" are on the track clock frame.position unless said.

line.rect
vec4f · view points
the box on screen: x, y of its (0, 0) and its width and height, after scale
line.size
vec2f · line points
the box: the column's width, the rows' height
line.scale
f32 · 0.85..1
the host's scale of the line (lines other than the focus line are smaller), applied
line.fade
f32 · 0..1
the host's fade: near the column's top and bottom edges, while the song changes. Applied to what lyric returns
line.texRect
vec4f · line points
the area the quad and textures cover: x, y, width, height
line.texelsPerPoint
f32 · ≤ 3
texture pixels per line point
line.em
f32 · line points
the lyrics' font size
line.pad
f32 · line points
the pad, layout.pad * em
line.index
f32 · 0..
the line's place in the track (breaks counted)
line.kind
f32 · 0, 1
0 a sung line, 1 an instrumental break (three dots, below)
line.distance
f32 · lines
where the line is shown, in lines from the anchor: 0 resting on it, −1 where the line above rests, +2 two below. Fractional and eased while the stack glides, the cascade included; it follows a hand scroll too
line.state
f32 · 0, 1, 2
CHROMA_UPCOMING before start, CHROMA_ACTIVE from start until sungEnd, CHROMA_SUNG after. Several lines can be active at once (duets)
line.singing
f32 · 0..1
eased toward 1 while active, 0 otherwise (τ 0.15 s)
line.opacity
f32 · 0..1
the stack's suggested opacity at this distance (B6). **Not applied**: multiply by it to dim the lines around the focus the usual way
line.blur
f32 · ems
the depth blur the Lyrics settings ask for at this distance. **Not applied**
line.start
f32 · s
when the line starts and ends (its own end; never before start)
line.end
f32 · s
when the line starts and ends (its own end; never before start)
line.duration
f32 · s
end − start
line.sungEnd
f32 · s
when its singing is over, its backing row included
line.now
f32 · s
seconds into the line, frame.position − start: negative before it starts. Word times are on this clock
line.progress
f32 · 0..1
now / duration, clamped
line.activeWord
f32 · −1..
the last lyrics word (or dot) whose start ≤ now, as its index among all the line's words, every part counted, which is what chromaWord takes (the first 255 only); −1 before the first
line.nextStart
f32 · s
the next line's start; 10000 for the last
line.prevEnd
f32 · s
the line before's sungEnd; 0 for the first
line.seed
f32 · 0..1
stable for this line of this track (lineSeed in assemble.mjs)
line.side
f32 · 0, 1
0 the leading voice, 1 a duet's other voice (laid against the far edge with align start)
line.align
f32 · 0, 0.5, 1
where the rows sit in the box: left, centre, right
line.wordCount
f32
entries in the line data
line.rowCount
f32
every part
line.lineTiming
f32 · 1, 2
2 the words timed by the source, 1 estimated from the line's times
line.parts
f32 · bits
1 << part for each part the box holds
line.velocity
vec2f · points/s
the box's motion on screen, for stretch and motion blur
Inputs: frame.<name>
The same for every line and the background in a frame.

frame.resolution
vec2f · px
the drawable in pixels
frame.viewSize
vec2f · points
the view
frame.pixelRatio
f32
pixels per point (3 on most iPhones)
frame.safeArea
vec4f · points
insets: top, right, bottom, left
frame.column
vec4f · points
the lyrics' room: x, y, width, height. Lines are laid out across its width and fade near its top and bottom
frame.anchor
f32 · points
y where the focus line's box top rests
frame.em
f32 · points
the lyrics' font size
frame.time
f32 · s
seconds drawn; stops while not drawing, starts again at 0 when the track changes and wraps to 0 every 3600 s, so it never loses precision: a pattern moving with it jumps once there
16.8
frame.deltaTime
f32 · s, 0..0.1
since the previous frame
frame.frameIndex
u32 · 0..
frames since this shader loaded or the size changed
frame.position
f32 · s
seconds into the track on the lyrics' clock (the player's position less the Timing delay), advancing smoothly between the player's reports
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
frame.rate
f32
playback rate (Speed and pitch), 1 normally; 0 is not used for paused
frame.sinceTrackChange
f32 · s
since this track came on
frame.trackSeed
f32 · 0..1
stable per track (the player shaders' trackSeed)
frame.lineCount
f32
lines in the track, breaks included
frame.focusLine
f32 · 0..
the line the stack rests on: the earliest still being sung, else the last begun; 0 before the first
frame.focus
f32
the stack's eased position in lines, gliding from one focusLine to the next
frame.timing
f32 · 1, 2
2 words timed by the source, 1 lines timed and words estimated (the finest of the track's lines)
frame.inBreak
f32 · 0..1
eased toward 1 while an instrumental break is the focus line
frame.nextLineIn
f32 · s
until the next line starts; 10000 for none
frame.sinceLineChange
f32 · s
since focusLine changed
frame.color0
vec4f · sRGB 0..1
the cover's palette, as the player shaders get it: the most vivid colour, a second far round the wheel, the overall shade dimmed
frame.color1
vec4f · sRGB 0..1
the cover's palette, as the player shaders get it: the most vivid colour, a second far round the wheel, the overall shade dimmed
frame.color2
vec4f · sRGB 0..1
the cover's palette, as the player shaders get it: the most vivid colour, a second far round the wheel, the overall shade dimmed
frame.accent
vec4f · sRGB 0..1
the app's accent colour (it may follow now playing)
frame.sungColor
vec4f · sRGB 0..1, alpha
the user's lyrics colours for lit and unlit words (white unless their Style sets them)
frame.unsungColor
vec4f · sRGB 0..1, alpha
the user's lyrics colours for lit and unlit words (white unless their Style sets them)
frame.dim
f32 · 0.1..0.6
the user's Unsung brightness
frame.glow
f32 · 0..2
the user's Glow (1 default)
frame.fade
f32 · 0..1
the whole layer's opacity (appearing, song changes), applied to background
frame.reduceMotion
f32 · 0, 1
the phone asks for reduced motion: keep things still
frame.lowPower
f32 · 0, 1
Low Power Mode or a warm phone: the host draws at most 30 frames a second; simplify if you can
frame.landscape
f32 · 0, 1
the landscape lyrics screen
frame.preview
f32 · 0, 1
a settings or web preview with a made-up song
frame.backgroundOn
f32 · 0, 1
1 while background is drawn; 0 when the user switched it off (or the shader has none): lines over the player's own background
frame.backgroundScale
f32 · 0.25..1
the background's pixels over the drawable's, per side
frame.sightCount
f32 · 0..16
lines drawn this frame
frame.sightRects
array<vec4f, 16> · view points
each line drawn, nearest the focus first: its box on screen (as line.rect); read with chromaSightRect(k)
frame.sightLines
array<vec4f, 16>
and its index, distance, state, and opacity × fade; chromaSightLine(k)
frame.paramSlots
array<vec4f, 4>
the manifest's params; read as params.<id> or chromaParam(i)
frame."audio"
all 0 without it
frame.level
f32 · 0..1
loudness
0.60
frame.bass
f32 · 0..1
under 150 Hz
0.57
frame.mid
f32 · 0..1
150 Hz–2 kHz
0.48
frame.treble
f32 · 0..1
2–12 kHz
0.22
frame.beat
f32 · 0..1
1 on a detected beat, fading (×e^−5t)
1.00
frame.beatPhase
f32 · 0..1
through the current beat at bpm, 0 on a detected beat; 0 while bpm is 0
0.01
frame.beatCount
f32 · 0..
beats so far
33.0
frame.bpm
f32 · 0 or ~50..182
tempo; 0 while unknown
118
frame.energy
f32 · 0..1
loudness over the last few seconds
0.53
frame.brightness
f32 · 0..1
where the sound's weight sits, low to high
0.41
frame.motion
f32 · s
a clock running faster the louder the song (0.35..1.25 × real time)
frame.heard
f32 · 0..1
eased toward 1 while sound reaches the ears
frame.key
array<vec4f, 3> · 0..1
the 12 pitch classes; chromaKey(i)
frame."tilt"
0 without it
frame.tilt
vec2f · −1..1
how the phone is tipped from how it is held: x > 0 the right side went down, y > 0 the top went away
frame.gyro
vec4f · rad/s
rotation rate about the screen's x (right), y (up) and z (toward you) axes, eased; w 0
frame."artwork"
frame.artworkReady
f32 · 0..1
the artwork texture holds this track's cover, eased ~0.4 s
frame."touch"
0 without it (and on apps before it: such a shader is only offered to apps that know touch, B10)
frame.touches
array<vec4f, 4> · view points
per finger slot: x, y in view points (y down), phase (0 none, 1 down and still this frame, 2 moved this frame, 3 released), id (1, 2, … a new one per finger, 0 for none)
frame.touchTimes
array<vec4f, 4> · s, points/s
per slot: seconds since it went down, seconds since it went up (0 while down), velocity x, y in points a second
frame.tap
vec4f
the last tap: x, y in view points, seconds since it (10000 before any), taps in its streak (1 a tap, 2 a double tap…)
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
the first two fingers' distance over what it was when the second went down; 1 with fewer than two
frame.tapCount
f32
taps, fingers down and fingers up since the shader loaded
frame.downCount
f32
taps, fingers down and fingers up since the shader loaded
frame.upCount
f32
taps, fingers down and fingers up since the shader loaded
frame.newTaps
f32
the same since the last frame drawn: above 0 on exactly one frame per event, so a shader reacts to each tap once
frame.newDowns
f32
the same since the last frame drawn: above 0 on exactly one frame per event, so a shader reacts to each tap once
frame.newUps
f32
the same since the last frame drawn: above 0 on exactly one frame per event, so a shader reacts to each tap once
frame."images"
0 without it
frame.imageReady
vec4f · 0..1
per image slot (imageReady[images.<id>]): its texture holds the manifest's image, eased ~0.4 s; 0 for a slot without one
frame.imagesReady
f32 · 0..1
the lowest imageReady of the manifest's images
Colours ease over ~0.6 s when the cover changes.

Words, rows and parts
A line's words are the source's timed pieces: words, or syllables that go on a word (CHROMA_WORD_JOINED). Each has a span and times; each row a place. Read them with chromaWord(i) and chromaRow(j):

struct ChromaWord { x0: f32, x1: f32, start: f32, end: f32, row: i32, part: i32, flags: u32, index: i32 }
struct ChromaRow  { top: f32, height: f32, baseline: f32, part: i32, x0: f32, x1: f32, firstWord: i32, wordCount: i32 }
x0
where the word's glyphs start and end along its row, in line points (its advance, without the letter spacing after its last letter)
x1
where the word's glyphs start and end along its row, in line points (its advance, without the letter spacing after its last letter)
start
when it is sung, in seconds on the line's clock (compare with line.now)
end
when it is sung, in seconds on the line's clock (compare with line.now)
row
its row
part
which text it belongs to, CHROMA_PART_* below
flags
CHROMA_WORD_JOINED (no space before it), CHROMA_WORD_ESTIMATED (times estimated from the line's), CHROMA_WORD_RTL (right to left: the sweep runs from x1 to x0), CHROMA_WORD_UNTIMED (a translation's: times shared out over the line)
index
its place among the words of its part, 0 first
top
in line points; baseline below top
height
in line points; baseline below top
baseline
in line points; baseline below top
x0
its glyph extent and its words
x1
its glyph extent and its words
firstWord
its glyph extent and its words
wordCount
its glyph extent and its words
CHROMA_PART_LYRICS
0
the line, in the manifest's font at em
CHROMA_PART_PRONUNCIATION
1
how it sounds in Latin letters, 0.67 em, each word timed with the word it spells
CHROMA_PART_TRANSLATION
2
the line in another language, 0.54 em. Untimed: the line's span is shared out over its words by width, so it sweeps along with the line
CHROMA_PART_BACKING
3
the backing vocals, at the user's backing size (0.62 em by default), timed on their own, often a beat behind
CHROMA_PART_BACKING_PRONUNCIATION
4
the backing's pronunciation
CHROMA_PART_RUBY
5
furigana over kanji; reserved, contract 1 hosts don't draw it
CHROMA_PART_DOTS
6
an instrumental break's three dots
**Which word a pixel belongs to.** Every texel of a line belongs to a word: the row whose band it is in (between two rows, the nearer; above the first and below the last, those), then the word in that row whose span it is in or nearest to (the gap between two words split halfway; left of the first and right of the last, those). So the pad around a word, and the gap after it, share its timing: a glow lights with its word. It also means chromaWordAt answers −1 only for a line without words, never for a pixel far from the letters: to tell where nothing is near, test chromaNear(p, reach) (or the glyph channels) and return vec4f(0.0) early there. Most of a quad is pad, so this is a shader's biggest saving; an effect drawn away from the letters (a flame above them, an extrusion, a shadow) tests the point it is drawn from as well.

**The sweep.** Across a word, the sweep moves evenly from start at x0 to end at x1 (from x1 to x0 for right-to-left). chromaSweepAt(p) is when it reaches p; chromaAgeAt(p) = line.now − chromaSweepAt(p) is how long ago it did: negative before, so smoothstep(0.0, 0.1, chromaAgeAt(p)) lights each letter as it is sung and keeps it lit. A word timed only by its line, with the user's word sweep off, has start = end = 0: the whole line lights as it starts.

**Instrumental breaks** are lines of their own (line.kind 1) where the singing pauses for 7 s or more, before the first line too: one row of three dots (part dots) where the lyrics would be, filled circles 0.5 em across, each a word lit over its third of the break, so a shader that lights words lights the dots in turn.

Textures and helpers
chromaGlyphs(p)
vec4f
the glyph texture at line point p: r coverage, g small blur, b large blur, a distance field. 0 outside texRect
chromaInk(p)
f32
0..1 letter coverage, anti-aliased
chromaInkBlur(p)
f32
the letters blurred ~0.05 em (σ): soft edges; 0.5 runs along the outline; a height field rising inside strokes
chromaInkGlow(p)
f32
blurred ~0.15 em (σ): glows, shadows, haloes
chromaInkDistance(p)
f32
signed distance to the outline in ems, negative inside, clamped to ±CHROMA_DISTANCE_SPREAD (0.25): crisp outlines, insets, bevels at any scale
chromaInkNormal(p, height)
vec3f
the letters' surface normal from the small blur (x right, y down, z toward you); height flattens it (0.2 steep, 1 nearly flat)
chromaWordAt(p)
i32
the word owning p (every pixel of a line with words has one); −1 only for a line with none
chromaNear(p, reachEm)
bool
whether letters may lie within reachEm ems of p: the large blur at p (it shows letters up to ~0.35 of their own ems away) and, for a longer reach up to ~1 em, eight points round p. False: nothing that near, skip the work
chromaWord(i)
ChromaWord
the line data
chromaRow(j)
ChromaRow
the line data
chromaSweep(w, x)
f32
when the sweep reaches x in word w, s on the line's clock
chromaSweepAt(p)
f32
the same for the word owning p; CHROMA_NEVER (10000) for a line with no words
chromaAgeAt(p)
f32
line.now − chromaSweepAt(p)
chromaWordProgress(i)
f32
0..1 how much of word i is sung
chromaRowAt(p)
i32
the owning word's row and part, −1 for a line with no words
chromaPartAt(p)
i32
the owning word's row and part, −1 for a line with no words
chromaRowY(p)
f32
where p sits down its row: 0 its top, 1 its bottom, past them in the gaps and the pad
chromaViewPoint()
vec2f
this pixel in view points (both functions)
chromaToView(p)
line points ↔ view points
chromaFromView(v)
line points ↔ view points
chromaPixel()
f32
one pixel in the running function's points
chromaSightRect(k)
line k drawn this frame, nearest first (above)
chromaSightLine(k)
line k drawn this frame, nearest first (above)
chromaSpectrum(x)
f32
"audio": 0..1 spectrum at x 0..1 (30 Hz → 16 kHz, log), 128 bands
chromaWave(x)
f32
"audio": −1..1 oscilloscope at x 0..1
chromaKey(i)
f32
"audio": pitch class i (0 C … 11 B), wrapping
chromaArtwork(uv)
vec4f
"artwork": the cover (square, 256 px) at uv 0..1 from its **top** left; grey (40, 40, 46) until artworkReady
chromaPrevious(v)
vec4f
"previous": what the lyrics layer showed at view point v last frame (premultiplied, half resolution, background and lines); 0 at frame 0
chromaLineMap(v)
vec4f
"lineMap": every line drawn this frame at view point v at a quarter of the resolution, the strongest winning: r coverage, g large blur, b large blur where sung, a large blur of lines being sung; each × the line's opacity × fade
chromaImage(i, uv)
vec4f
"images": the manifest's image i (images.<id>) at uv 0..1 from its **top** left: premultiplied, 0 outside it (Images below)
chromaSprite(i, index, uv)
vec4f
"images": cell index of image i's sheet (left to right, the top row first, wrapping) at uv over the cell; never bleeds into a neighbour
chromaImageTile(i, uv)
vec4f
"images": image i repeated, one copy per unit of uv, seamless for both filters
chromaImageFit(i, p, rect)
vec4f
"images": image i as large as fits in rect (x, y top left, width, height, in p's points), centred, never stretched
chromaImageSize(i)
vec2f
"images": its size in pixels, its sheet's columns and rows, from the manifest (known before the image is in)
chromaImageFrames(i)
vec2f
"images": its size in pixels, its sheet's columns and rows, from the manifest (known before the image is in)
images.<id>
"images": each image's slot by id (its place in the list), the number of images
CHROMA_IMAGE_COUNT
"images": each image's slot by id (its place in the list), the number of images
chromaParam(i)
f32
param slot i (0..15)
chromaOver(top, under)
vec4f
premultiplied top over under
chromaHalo(p, strength)
vec4f
a soft premultiplied black halo round the letters while backgroundOn is 0, nothing while the background is drawn: chromaOver(colour, chromaHalo(p, 0.5)) keeps a line readable over any cover
chromaHsv(h, s, v)
vec3f
HSV 0..1 to sRGB
chromaHash(p)
f32
0..1 hash, value noise, five octaves of it
chromaNoise(p)
f32
0..1 hash, value noise, five octaves of it
chromaFbm(p)
f32
0..1 hash, value noise, five octaves of it
CHROMA_PI
constants
CHROMA_TAU
constants
CHROMA_NEVER
constants
CHROMA_DISTANCE_SPREAD
constants
CHROMA_UPCOMING
state, parts, flags
CHROMA_ACTIVE
state, parts, flags
CHROMA_SUNG
state, parts, flags
CHROMA_PART_*
state, parts, flags
CHROMA_WORD_*
state, parts, flags
The textures and the sampler are globals too: chromaGlyphTexture (texture_2d<f32>), chromaWordTexture (texture_2d<u32>, read with textureLoad), chromaLineDataTexture (texture_2d<f32>, textureLoad only), chromaSoundTexture, chromaArtworkTexture, chromaPreviousTexture, chromaLineMapTexture, chromaImage0Texture … chromaImage3Texture (image slot 0..3), and chromaSampler (linear, clamp to edge). All are top row first, which is y down like everything here, and none has mipmaps: textureSampleLevel(t, chromaSampler, uv, 0.0) or textureLoad.

The glyph channels are made per part at that part's own font size, so a translation's glow is as wide in its ems as the lyrics' in theirs. Where two parts' blurs meet, the larger value wins.

Images
With "images" in uses a shader draws up to four pictures uploaded with it in the editor (a paper to write on, a pencil mark that grows word by word, a texture inside the letters), listed in the manifest's images and read by id, exactly as the player shaders' contract Part A "Images" has them, with three differences: uv is 0..1 from the image's **top** left (y down, like chromaArtwork); chromaImageFit takes its rect and point in points (p's, or view points in background); and there are no mipmaps ("mips" is refused: this contract's sampler has no mip filter), so no chromaImageBlur.

"uses": ["images"],
"images": [
  { "id": "paper", "file": "paper.webp" },
  { "id": "mark", "file": "mark.webp", "filter": "nearest", "frames": [4, 1] }
]
fn background(p: vec2f) -> vec4f {
    return chromaImageTile(images.paper, p / 256.0) * frame.imageReady[images.paper];   // one copy every 256 points
}
The fields (id, file, filter, frames; the server's slot, hash, width, height, bytes), the limits (4 images, each side 2–2048 px, 4 Mpx and 2 MB in all; uploads PNG, JPEG or WebP up to 5 MB, stored as WebP, never resized), colour (sRGB, premultiplied: keep data opaque), sprites, loading (imageReady, imagesReady, sizes known before) and the reserved name images are the player shaders'. Image textures are bound in both passes.

The background
background draws the whole view behind the lines once a frame, at backgroundScale of the resolution (default 0.5): scrims that keep glowing text readable over bright artwork, walls, skies, light the lines cast. It knows where the lines are from chromaSightRect(k) / chromaSightLine(k), and with "lineMap" what they look like (chromaLineMap, made before it this frame): a neon sign's light on the wall behind it is chromaLineMap(p).b spread around. Whatever it leaves at alpha 0 shows the player's own background (artwork, Fluid, the Visualizer's) through. A shader without background draws nothing there.

**Switching it off.** The user can turn a shader's background off (the Background switch in its Adjust sheet, the editor's preview), to keep only what the lines draw over the player's own background. frame.backgroundOn is then 0, and a line that needed the background behind it to read (dark ink on a paper, a glow on a dark wall) adapts: lighter colours, a soft dark halo of its own (chromaInkGlow). A shader whose lines only make sense on its background says "background": "required" in the manifest, and the switch isn't offered. In the app the switch starts off, so an optional background shows only once the user turns it on.

Params
As the player shaders': each manifest param becomes a field of the global params; the app shows them in an Adjust sheet and the web editor beside the preview.

"params": [
  { "id": "speed", "label": "Speed", "type": "float", "min": 0, "max": 2, "default": 1, "step": 0.05 },
  { "id": "tint", "label": "Tint", "type": "color", "default": "#2f5bff" },
  { "id": "mirror", "label": "Mirror", "type": "toggle", "default": true }
]
let t = frame.time * params.speed;     // f32
let c = params.tint;                   // vec3f, sRGB 0..1
if (params.mirror > 0.5) { ... }       // toggle: 0 or 1
float and toggle take one slot, color three, 16 in all, in manifest order.

Fonts
The text is the host's: it lays out and rasterises every line in the manifest's font, from the Workshop's font pack (OFL families in R2, custom_spotify/fonts-pack/catalog.json), never San Francisco, so the web preview and the phone draw the same letters. family is a family name from the catalog ("Tilt Neon", "Fraunces"); the phone downloads it like any Workshop font before it draws. weight sets a variable font's wght axis (or picks the nearest static file), italic takes the family's italic file (a family without one stays upright), case upper- or lower-cases the text, tracking adds letter spacing in ems, size scales the user's text size, lineHeight sets the row height in ems. Pronunciation and translation use the same family at a weight of at most 600. Characters the family lacks come from the platform's fallback fonts (B6).

Manifest
contract
required
1
kind
required
"lyrics": a lyrics manifest can't be taken for a player shader's, or the other way
name
required
1–40 characters
description
optional
up to 200 characters
fps
optional
30, 60 (default) or 120: the most frames a second worth drawing (lines move at this rate too)
font
required
family (required, 1–64, a pack family), weight 100–900 (400), italic (false), case none/upper/lower (none), tracking −0.1–0.5 em (0), size 0.6–1.6 (1), lineHeight 1–2 em (1.2)
layout
optional
align start/center/end (start: a line's own edge, a duet's second voice the far one), spacing 0.5–3 times the gap between lines (1), pad 0.25–2 em (1)
background
optional
"optional" (default): the user may switch the background off; "required": they can't. Only with a background function
backgroundScale
optional
0.25–1, default 0.5
uses
optional
any of "audio", "tilt", "artwork", "previous", "lineMap", "touch", "images"; the host does that work only when listed, so list only what is read
images
optional
up to 4 images (Images above); needs "images" in uses, and "images" needs it
animated
written by the server
true or false, from assemble()'s animated (B1): whether the shader reads a clock. Absent means true. Authors don't write it; a value they write is checked and replaced
params
optional
as above. id: a lowercase letter then letters and digits, ≤ 32, unique, not a WGSL keyword. label 1–32 characters. float: min < max, default within, optional step > 0. toggle: default true/false. color: default "#rrggbb"
Unknown fields are rejected.

audio
level … heard, key, chromaSpectrum, chromaWave, chromaKey
the output tap, an FFT and the tempo tracker every frame
tilt
tilt, gyro
Core Motion at ≥ 30 Hz
artwork
chromaArtwork, artworkReady
the cover uploaded as a texture
previous
chromaPrevious
a half-resolution 16-bit copy of every frame
lineMap
chromaLineMap
a quarter-resolution pass over every line before the background
touch
touches, touchTimes, tap, touchCount, touchDown, sinceTouch, pinch, tapCount, downCount, upCount, newTaps, newDowns, newUps
watching the lyrics view's touches; it never takes them from the view (tapping a line still seeks)
images
images.<id>, chromaImage, chromaSprite, chromaImageTile, chromaImageFit, chromaImageSize, chromaImageFrames, imageReady, imagesReady
fetching, checking and decoding the images, a texture each while the shader draws
Rules
At most 128 KB (UTF-8).
The contract owns the entry points and resources: no @vertex, @fragment, @compute, @group, @binding, @builtin, @location, @interpolate, @invariant, @workgroup_size, @id, @blend_src; no override; no enable, requires or diagnostic directives; module-scope variables are var<private> only.
Reserved at module scope: frame, line, params, images with "images", and names starting chroma or Chroma followed by an uppercase letter, digit or _, or CHROMA_. lyric and background must be the functions above. Locals may shadow anything.
Reading an input of a use the manifest doesn't list is an error that names the use.
Don't declare a WGSL built-in's name at module scope (fn mix, const vec2f).
textureSample and textureSampleBias are rejected: use textureSampleLevel(..., 0.0).
Keep array indices and textureLoad coordinates in range; the helpers clamp theirs.
dpdx, dpdy, fwidth must sit in uniform control flow (browsers enforce it; naga doesn't).
WGSL is stricter than GLSL/MSL: smoothstep(low, high, x) needs low < high; max(v, 0.0) needs max(v, vec2f(0.0)); loop variables are var.
Keep the words readable while they are sung: whatever the look, the line being sung must read as text.
Avoid pow(x, y) where x can be negative (pow((a - b) / w, 2.0)): under Metal's fast math it is NaN and the pixel drops out. Write x * x, or pow(max(x, 0.0), y). Guard normalize of a vector that can be zero and a division by a sin or cos.
Cost: every line in sight runs lyric over its whole quad, pad included, at full resolution, every frame. Return early where chromaNear says nothing is near. The host lowers the frame rate until the GPU time stays under 40 % of the frame interval and sets the shader aside (the normal lyrics take over) when it averages over 25 ms of GPU a frame at 30 frames a second or faults the GPU. Loops are bounded by the compiler; an endless one gets the shader set aside.
Example
// Letters that light white as they are sung, with a soft glow in the accent, dim before.
fn lyric(p: vec2f) -> vec4f {
    let lit = smoothstep(0.0, 0.08, chromaAgeAt(p));
    let ink = chromaInk(p);
    let glow = chromaInkGlow(p) * lit * params.glow;
    let colour = mix(frame.unsungColor.rgb * frame.dim, vec3f(1.0), lit);
    return chromaOver(vec4f(colour * ink, ink), vec4f(frame.accent.rgb * glow, 0.0)) * line.opacity;
}
{ "contract": 1, "kind": "lyrics", "name": "Glow", "font": { "family": "Geist", "weight": 700 },
  "layout": { "pad": 0.6 },
  "params": [{ "id": "glow", "label": "Glow", "type": "float", "min": 0, "max": 2, "default": 1 }] }
The built-in Builtins/neon.wgsl (Neon Sign) shows a background, the line map and parts.

