// A small touying theme for the imbuf slides. All decoration is generated, no image files.
#import "@preview/touying:0.8.0": *

#let palette = (
  ink: rgb("#0f172a"),
  night: rgb("#1e1b4b"),
  text: rgb("#1e293b"),
  muted: rgb("#64748b"),
  line: rgb("#e2e8f0"),
  surface: rgb("#f8fafc"),
  code: rgb("#f1f5f9"),
  accent: rgb("#6366f1"),
  cyan: rgb("#06b6d4"),
  warm: rgb("#f97316"),
  green: rgb("#10b981"),
  red: rgb("#f43f5e"),
)
#let accent-gradient = gradient.linear(palette.accent, palette.cyan, palette.warm)

/// A grid of rounded "pixels", tinted along the accent gradient. Deterministic, so every
/// compilation looks the same.
#let pixels(columns: 8, rows: 6, size: 1em, gap: 0.25em, fade: true, strength: 1.0) = {
  let total = columns + rows - 2
  grid(
    columns: columns,
    gutter: gap,
    ..for y in range(rows) {
      for x in range(columns) {
        let t = if total == 0 { 0% } else { (x + y) / total * 100% }
        let alpha = (if fade { 100% - calc.rem(x * 7 + y * 3, 5) * 16% } else { 100% }) * strength
        (box(width: size, height: size, radius: size / 4, fill: accent-gradient.sample(t).transparentize(100% - alpha)),)
      }
    },
  )
}

/// Rounded box with a colored left edge
#let card(title: none, color: palette.accent, height: auto, body) = block(
  width: 100%,
  height: height,
  fill: color.lighten(94%),
  stroke: (left: 3pt + color),
  radius: (right: 8pt),
  inset: (x: 0.9em, y: 0.75em),
  {
    if title != none {
      text(weight: "semibold", fill: color.darken(25%), title)
      v(0.15em)
    }
    body
  },
)

/// Small rounded label
#let pill(color: palette.accent, body) = box(
  fill: color.lighten(85%),
  inset: (x: 0.55em, y: 0.28em),
  radius: 1em,
  text(size: 0.72em, weight: "semibold", fill: color.darken(30%), body),
)

/// A statement with a bold lead-in and a muted explanation, marked with a "pixel"
#let point(title, color: palette.accent, body) = grid(
  columns: (auto, 1fr),
  column-gutter: 0.6em,
  align: top,
  move(dy: 0.3em, box(width: 0.5em, height: 0.5em, radius: 1.5pt, fill: color)),
  {
    text(weight: "semibold", fill: color.darken(20%), title)
    linebreak()
    text(size: 0.85em, fill: palette.muted, body)
  },
)

/// A concept with an example and a caption, in a card of the given height
#let concept(title, example, caption, color: palette.accent, height: 100%) = card(
  title: title,
  color: color,
  height: height,
)[
  #text(size: 1.15em, weight: "bold", fill: color.darken(15%), example) \
  #text(size: 0.8em, fill: palette.muted, caption)
]

/// A big number or word with a caption, for overviews
#let stat(value, caption, color: palette.accent) = card(color: color)[
  #text(size: 1.5em, weight: "bold", fill: color.darken(15%), value) \
  #text(size: 0.85em, fill: palette.muted, caption)
]

#let slide(
  config: (:),
  repeat: auto,
  setting: body => body,
  composer: auto,
  ..bodies,
) = touying-slide-wrapper(self => {
  // Section and slide title stay at the top, the content is centered in the space below
  let header(self) = {
    set std.align(top)
    pad(x: 2.4em, top: 1.1em, context {
      text(size: 0.6em, weight: "semibold", tracking: 0.12em, fill: palette.accent, upper(
        utils.display-current-heading(level: 1),
      ))
      v(-0.5em)
      text(size: 1.5em, weight: "bold", fill: palette.ink, utils.display-current-heading(level: 2))
    })
  }
  let footer(self) = {
    set std.align(bottom)
    set text(size: 0.55em, fill: palette.muted)
    pad(x: 2.4em, bottom: 0.7em, components.left-and-right(
      text(weight: "semibold", self.info.title),
      // Counts slides, not pages: animation steps (`#pause`) keep the number
      context utils.slide-counter.display() + " / " + utils.last-slide-number,
    ))
    components.progress-bar(height: 3pt, palette.accent, palette.line)
  }
  let self = utils.merge-dicts(
    self,
    config-page(
      fill: white,
      header: header,
      footer: footer,
      // The pixel motif of the title slide, small and faint in the corner
      background: place(top + right, dx: -1.6em, dy: 1.4em, pixels(
        columns: 4,
        rows: 2,
        size: 0.45em,
        gap: 0.18em,
        strength: 0.35,
      )),
    ),
  )
  touying-slide(self: self, config: config, repeat: repeat, setting: body => {
    set std.align(horizon)
    setting(body)
  }, composer: composer, ..bodies)
})

/// Slide with a dark gradient background. `body` is content or a function of `self`.
#let dark-slide(config: (:), body) = touying-slide-wrapper(self => {
  // Counted like any other slide, so the number increments whenever the slide changes
  self = utils.merge-dicts(
    self,
    config-page(
      margin: (x: 3em, y: 2.5em),
      fill: gradient.linear(palette.ink, palette.night, angle: 30deg),
      footer: none,
      background: none,
    ),
  )
  touying-slide(self: self, config: config, setting: it => {
    set text(fill: white)
    show link: set text(fill: palette.cyan.lighten(40%))
    it
  }, if type(body) == function { body(self) } else { body })
})

#let title-slide(..args) = dark-slide(self => grid(
  columns: (1.25fr, 1fr),
  align: horizon,
  {
    pill(color: palette.cyan)[Rust #sym.dot.c MPL-2.0]
    v(0.4em)
    text(size: 3.4em, weight: "bold", tracking: -0.02em, self.info.title)
    v(-0.6em)
    text(size: 1.15em, fill: palette.cyan.lighten(40%), self.info.subtitle)
    v(1.2em)
    set text(size: 0.75em, fill: palette.line)
    self.info.author
    [ #sym.dot.c ]
    utils.display-info-date(self)
    linebreak()
    args.pos().join()
  },
  align(right, pixels(columns: 7, rows: 7, size: 1.5em, gap: 0.35em)),
))

// Touying doesn't count its section headings, so the section slides count themselves
#let section-counter = counter("imbuf-section")

#let new-section-slide(config: (:), body) = dark-slide(config: config, section-counter.step() + context {
  let number = section-counter.get().first()
  set std.align(horizon)
  text(size: 3.5em, weight: "bold", fill: accent-gradient, if number < 10 { "0" } + str(number))
  v(-1.2em)
  text(size: 2em, weight: "bold", utils.display-current-heading(level: 1))
  v(-0.4em)
  box(width: 4em, height: 4pt, radius: 2pt, fill: accent-gradient)
  body
})

#let focus-slide(body) = dark-slide(align(center + horizon, {
  pixels(columns: 6, rows: 1, size: 0.7em, gap: 0.3em)
  v(0.6em)
  text(size: 2.4em, weight: "bold", body)
}))

#let notes(self: none, ..args) = touying-notes(
  self: self,
  header: self => pad(x: 32pt, y: 16pt, text(fill: white, utils.display-current-heading(depth: self.slide-level))),
  header-fill: palette.accent,
  fill: white,
  ..args,
)

#let imbuf-theme(..args, body) = {
  set text(font: "IBM Plex Sans", size: 19pt, fill: palette.text)
  set par(leading: 0.6em)
  set list(
    spacing: 0.75em,
    marker: move(dy: -0.12em, box(width: 0.42em, height: 0.42em, radius: 1.5pt, fill: palette.accent)),
  )
  set table(stroke: none, inset: (x: 0.6em, y: 0.5em))
  show table.cell.where(y: 0): set text(weight: "semibold", fill: palette.muted, size: 0.8em)
  show raw: set text(font: "IBM Plex Mono")
  show raw.where(block: false): box.with(
    fill: palette.code,
    inset: (x: 0.25em),
    outset: (y: 0.25em),
    radius: 3pt,
  )
  show raw.where(block: true): set text(size: 0.8em)
  show raw.where(block: true): block.with(
    width: 100%,
    fill: palette.surface,
    stroke: 0.5pt + palette.line,
    radius: 8pt,
    inset: (x: 1em, y: 0.8em),
  )
  show strong: set text(fill: palette.accent.darken(15%), weight: "semibold")
  show link: set text(fill: palette.accent)

  show: touying-slides.with(
    config-page(
      ..utils.page-args-from-aspect-ratio("16-9"),
      margin: (x: 2.4em, top: 4.4em, bottom: 2.6em),
      header-ascent: 0em,
      footer-descent: 0em,
    ),
    config-common(
      datetime-format: "[month repr:long] [day padding:none], [year]",
      slide-fn: slide,
      notes-fn: notes,
      new-section-slide-fn: new-section-slide,
      zero-margin-footer: true,
    ),
    config-methods(alert: utils.alert-with-primary-color),
    config-colors(primary: palette.accent, neutral-lightest: white),
    ..args,
  )
  body
}
