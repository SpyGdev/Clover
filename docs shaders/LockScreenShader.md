About
A lock screen style turns each lyrics line into a still picture that the iPhone shows as the lock screen's artwork. A style is **CSS** and, optionally, an **HTML template**. Nothing runs: no scripts, no network, no URLs other than the cover.

The card
1080 × 1440 px (3:4). Some iOS versions take a square card (1080 × 1080); use cqh/% for vertical positions and the result follows.
px are card pixels. cqw / vw are 1 % of the card's width (10.8 px), cqh / vh 1 % of its height, em / rem follow the font size (the card's is 48 px).
On the lock screen the card fills the screen's width from just under the status bar. The compact clock sits over its top edge: var(--safe-top) (90 px) is where it ends. iOS blurs the lower part of the card more and more towards the media player, from about two thirds down: keep lines above var(--safe-bottom) (the bottom 432 px), and use that part for backgrounds. Measured on an iPhone; the editor's Lock screen preview draws the clock, the blur and the player over the card.
One picture per line. Nothing moves: animations and transitions are accepted and ignored.
The template
When a style has no template, this one is used:

<div class="card" data-kind="{{kind}}" data-index="{{index}}" data-count="{{count}}" lang="{{lang}}" dir="{{dir}}">
  <div class="bg"></div>
  {{#title}}<div class="meta"><span class="title">{{title}}</span> <span class="artist">{{artist}}</span></div>{{/title}}
  {{#prev}}<div class="prev" data-time="{{prevTime}}">{{prev}}</div>{{/prev}}
  <div class="line" data-time="{{time}}">{{#words}}<span class="w" style="--i: {{i}}">{{word}}</span> {{/words}}</div>
  {{#translation}}<div class="tr">{{translation}}</div>{{/translation}}
  {{#next}}<div class="next" data-time="{{nextTime}}">{{next}}</div>{{/next}}
</div>
Placeholders: kind (intro before the first line, line, gap for an instrumental break, outro), line (♪ on intro and gap cards), prev, next, translation, time, prevTime, nextTime (m:ss), index, count, progress (0..1), title, artist, album, lang, dir, and the words list with word and i (0-based). {{#name}}…{{/name}} shows its contents only when name has a value (and repeats them for words); {{^name}}…{{/name}} only when it hasn't. Values are escaped.

The device's own date and time, written the way its owner's Settings write them (language, calendar, 12/24 hour clock): clock (9:41 AM, or 21:41), hour, minute, period (AM or PM; empty on a 24 hour clock), date (Thursday, October 15), weekday, day, month, year. time is not the clock: it is where a line starts in the song. A card shows the moment it is drawn, and a style that uses any of these is drawn again when the minute changes, even in the middle of a long line or a break. The editor's preview shows your browser's time.

Allowed tags: div span p b i em strong small br section header footer main article aside figure figcaption h1–h6 blockquote q u s mark sup sub; any other becomes a span. Attributes are kept (class, id, style, data-*, lang, dir); on… attributes are dropped.

Built in, under every style at zero specificity:

:where(.card) { position: relative; width: 100%; height: 100%; overflow: hidden; box-sizing: border-box }
:where(.card > *) { position: relative; z-index: 2 }
:where(.card > .bg) { position: absolute; inset: 0; z-index: 0; background: var(--cover) center / cover }
So the cover fills the card on layer 0 and content sits on layer 2: decorations go on 1 (between) or 3 (on top).

Variables on the card
--cover
the album cover, url(cover): a square image, 1080 px at auto size
--accent
colours taken from the cover
--c1
colours taken from the cover
--c4
colours taken from the cover
--progress
where the line starts in the song, 0..1
--index
the line's number and how many there are
--count
the line's number and how many there are
--chars
the line's length, for sizing text to it
--words
the line's length, for sizing text to it
--hour
the device's hour (0 to 23) and minute (0 to 59) as plain numbers, for a dial: rotate(calc(var(--minute) * 6deg))
--minute
the device's hour (0 to 23) and minute (0 to 59) as plain numbers, for a dial: rotate(calc(var(--minute) * 6deg))
--fit
1 for a line of about 32 characters or less, down to 0.45 for a very long one: font-size: calc(9cqw * var(--fit)) keeps every line on the card
--card-width
the card in px
--card-height
the card in px
--safe-top
see above
--safe-bottom
see above
attr(data-…) works in content. env(name, fallback) reads --name.

CSS that works
**Selectors**: type, class, id, *, attributes (= ~= |= ^= $= *=, i), descendant > + ~, :first-child :last-child :only-child :nth-child() :nth-last-child() :first-of-type :last-of-type :nth-of-type() :nth-last-of-type() :only-of-type :not() :is() :where() :empty :root :lang(), ::before ::after. @media, @supports, @layer and @container apply their rules unconditionally.

**Values**: calc() min() max() clamp() round() mod() rem() abs() sign() sin() cos() tan() pow() sqrt(), var() with fallbacks; colours as hex, names, rgb() hsl() hwb() lab() lch() oklab() oklch() color-mix(), currentColor; !important.

**Layout**: display block, inline, inline-block, flex, inline-flex, none, contents (grid lays out as flex); position static, relative, absolute (fixed = absolute); insets; z-index; sizes with min/max and aspect-ratio; margins (sibling margins collapse; auto margins centre), padding, box-sizing; flexbox complete apart from baseline alignment; overflow: hidden.

**Text**: font and its parts (families from the font pack or iOS), line-height, letter-spacing, word-spacing, text-align, text-transform, text-indent, text-shadow, text-decoration, -webkit-text-stroke, -webkit-text-fill-color, white-space, overflow-wrap, text-wrap: balance, direction, box-decoration-break.

**Painting**: backgrounds in layers (colour, var(--cover), linear/radial/conic and repeating gradients; size, position, repeat incl. space/round, origin, clip incl. text, background-blend-mode), borders (solid, dashed, dotted, double) and border-radius (elliptical too), box-shadow (inset too), opacity, visibility, transform and translate/rotate/scale (2D), transform-origin, filter and backdrop-filter (blur, brightness, contrast, grayscale, hue-rotate, invert, opacity, saturate, sepia, drop-shadow), mix-blend-mode, isolation, clip-path (inset() circle() ellipse() polygon() path()), mask / -webkit-mask with gradients and the cover.

**Not supported** (the editor says so): images other than the cover, @font-face, @import, other pseudo-elements, 3D transforms, grid placement, floats, tables, counters, vertical-align, hyphenation.

Fonts
A family the phone doesn't have falls back to the system font. The Workshop's font pack (and every font iOS ships) works by family name: 'Space Mono', 'Instrument Serif', Georgia… Generic names: system-ui (SF Pro), serif (New York), monospace (SF Mono), ui-rounded (SF Pro Rounded). When a style is picked on the phone, the pack fonts it names are downloaded first.

Limits
CSS up to 64 KB, template up to 8 KB. A card that takes more than 2 s to render on the phone falls back to the Classic look for that song.