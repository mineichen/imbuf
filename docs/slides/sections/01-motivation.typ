#import "../common.typ": *

= Motivation

== Pixels live everywhere

#grid(
  columns: (1fr,) * 4,
  gutter: 0.8em,
  card(title: [Rust], color: palette.accent)[`Vec<u8>`, `Arc<[u8]>`],
  card(title: [OpenCV], color: palette.green)[`Mat`, own refcount],
  card(title: [Browser], color: palette.cyan)[`ImageBitmap`, canvas],
  card(title: [FFI], color: palette.warm)[cameras, C libraries],
)

#pause
#v(0.6em)
Every library has its own image type, so the pixels are *copied at every boundary*.

#pause
#v(0.4em)
#card(color: palette.accent)[
  *imbuf*: one set of image types for any storage, converted without copying a single pixel.
]

#speaker-note[
  Typical pipeline: decode with image-rs, process with OpenCV, show in the browser.
  Each step converts into its own image type, which costs a copy and an allocation.
]

== The core idea

imbuf only describes *what the memory looks like*:

#grid(
  columns: (1fr,) * 3,
  rows: 6.2em,
  gutter: 0.8em,
  concept([Element], [`u8`, `u16`, `f32`], [primitive type]),
  concept([Dimensions], [`N` × `w` × `h` × `[_; P]`], [channels, size, pixel elements], color: palette.green),
  concept([Storage], [`Vec`, `Arc`, `Mat`, ...], [owned or borrowed], color: palette.warm),
)

#pause
#v(0.8em)
Nothing more:
#h(0.4em) #pill(color: palette.red)[no color model]
#h(0.2em) #pill(color: palette.red)[no file formats]

#speaker-note[
  Everything else (color semantics, decoding, interop with OpenCV or image-rs) is built on top,
  mostly in separate crates.
]

== Why there is no RGB, RGBA or BGR

#grid(
  columns: (1fr, 1.15fr),
  gutter: 1.6em,
  [
    #text(size: 0.8em, fill: palette.muted)[OpenCV (`imread`)]
    #v(-0.4em)
    #for _ in range(2) { cell(c0)[B] + cell(c1)[G] + cell(c2)[R] + h(0.4em) }
    #v(0.1em)
    #text(size: 0.8em, fill: palette.muted)[image-rs, browser]
    #v(-0.4em)
    #for _ in range(2) { cell(c2)[R] + cell(c1)[G] + cell(c0)[B] + h(0.4em) }
    #v(0.4em)
    A color in the type (`Rgb8`) would force a *shuffle of every pixel* when
    loading from OpenCV: a hidden cost.
  ],
  [
    #pause
    - Most operators don't care what a channel means: filters, crop, thresholds, ...
    - Written once for `Image<[u8; 3], 1>`
    #pause
    - The application decides: with a newtype, or with a convention, which has less type
      safety

    ```rust
    pub struct BgrImage(pub Image<[u8; 3], 1>);
    pub type RgbImage = Image<[u8; 3], 1>;
    ```
  ],
)

#speaker-note[
  Shuffling BGR to RGB means touching every pixel, just to satisfy a type.
  Applications which care about color can add their own wrapper, everyone else doesn't pay for it.
]
