#import "../common.typ": *

= Ecosystem

== Why plugins are separate crates

#grid(
  columns: (1.75fr, 1fr),
  gutter: 1.2em,
  stack(
    spacing: 0.8em,
    point([No privileged storage])[Your plugin can do everything the official plugins can],
    point([No two-class APIs], color: palette.cyan)[
      No `From<opencv::Mat>` in imbuf, so `impl Into<DynamicImage>` favours no one
    ],
    uncover("2-", point([No system dependencies], color: palette.green)[
      Pure Rust core: no OpenCV, no glibc, builds e.g. for wasm
    ]),
    uncover("2-", point([Independent releases], color: palette.warm)[
      A new major `opencv` or `image` version doesn't break `imbuf`
    ]),
  ),
  // The core in the middle, the plugins around it: compact enough for half a slide
  align(center + horizon, diagram(
    spacing: (0.4em, 1.2em),
    node-inset: 0.45em,
    node-corner-radius: 6pt,
    edge-stroke: 0.9pt + palette.muted,
    node((1, 1), text(weight: "bold", fill: white)[imbuf], name: <core>, fill: palette.accent),
    ..(
      ((0, 0), "imbuf-image", <img>),
      ((2, 0), "imbuf-opencv", <cv>),
      ((0, 2), "imbuf-tiff", <tiff>),
      ((2, 2), "imbuf-websys", <web>),
    ).map(((pos, label, name)) => (
      node(pos, text(font: "IBM Plex Mono", size: 0.75em, label), name: name, stroke: 0.8pt + palette.line),
      edge(name, <core>, "-|>"),
    )).flatten(),
  )),
)

#speaker-note[
  Anyone can write a plugin with exactly the same possibilities as the official ones.
  The orphan rule is why: imbuf-opencv can't implement From<opencv::Mat> for imbuf::DynamicImage
  (both types are foreign), so it uses its own traits. If imbuf itself had such impls, generic
  APIs taking impl Into<DynamicImage> would favour the types imbuf happens to know.
]

== Plugins today

#grid(
  columns: (1fr, 1fr),
  gutter: 0.7em,
  card(title: [`imbuf-image`])[Conversions with image-rs 0.25, loader for all its formats],
  card(title: [`imbuf-opencv`], color: palette.green)[`Mat` without copies, copy-on-write via OpenCV's reference count],
  card(title: [`imbuf-tiff`], color: palette.warm)[Raw samples, e.g. `Image<f32, 1>`, one page per channel],
  card(title: [`imbuf-websys`], color: palette.cyan)[Browser decoders: smaller wasm, native speed],
)

```rust
let any  = imbuf_image::load_from_memory(bytes)?;         // DynamicImage
let tiff = imbuf_tiff::load_from_memory(bytes)?;          // DynamicImage, raw samples
let rgba = imbuf_websys::load_from_memory(bytes).await?;  // Image<[u8; 4], 1>
```

== Similar traits, different capabilities

```rust
// imbuf-image
trait ImageIntoImbuf { fn into_imbuf_dynamic(self) -> Result<DynamicImage, IntoImbufError>; }
trait ImbufAsImage { fn as_rust_image_dynamic(&self) -> Self::Result<'_>; }
// imbuf-opencv
trait OpencvIntoImbuf<'a> { fn into_imbuf_dynamic(self) -> opencv::Result<DynamicImageView<'a>>; }
trait ImbufAsOpencv { fn as_opencv(&self) -> opencv::Result<BoxedRef<'_, Mat>>; }
// imbuf-websys
async fn load_from_memory(data: &[u8]) -> Result<Image<[u8; 4], 1>, JsValue>;
```

#[
  #set text(size: 0.85em)
  #grid(
    columns: (1fr,) * 3,
    rows: 6.4em,
    gutter: 0.8em,
    card(title: [OpenCV], color: palette.green, height: 100%)[
      Borrows: `BoxedRef<'a, Mat>` #sym.arrow image with the lifetime `'a`
    ],
    card(title: [image-rs], height: 100%)[Only its own layouts: interleaved `u8`, `u16`, `f32`],
    card(title: [Browser], color: palette.cyan, height: 100%)[
      `Image<[u8; 4], 1>`, never `DynamicImage`: gray PNGs become RGBA
    ],
  )
]

#speaker-note[
  Same naming (into, as, as_mut), but each backend only supports what its library can represent.
  The browser always decodes to 8 bit RGBA, so the signature says so: no DynamicImage, which
  would suggest that grayscale or 16 bit images are preserved.
  That's another reason for separate crates: the core doesn't have to model the limits of each backend.
]

== Why `imbuf-tiff`?

#grid(
  columns: (1fr, 1fr),
  gutter: 1.2em,
  card(title: [Mainly: `f32` grayscale], color: palette.warm)[
    image-rs can't load an `Image<f32, 1>` today. `imbuf-tiff` keeps the raw samples:
    `u8`..`u64`, `i8`..`i64`, `f32`, `f64`.
  ],
  card(title: [Mixed channels], color: palette.cyan)[
    Each page becomes a channel, so the channels may differ in type (e.g. channel 1 `u16`,
    channel 2 `f32`) and size.
  ],
)

```rust
let gray: Image<f32, 1> = imbuf_tiff::load_from_memory(bytes)?.try_into()?;

let image = imbuf_tiff::load_from_memory(mixed)?;   // DynamicImage, one channel per page
let intensity: &[u16] = image.first().buffer()?;    // page 1: u16
let depth: &[f32] = image.last().buffer()?;         // page 2: f32, may be smaller
```

#speaker-note[
  Formats which need a conversion (CMYK, YCbCr, palette, 1 bit) are rejected,
  they are loaded with imbuf-image instead.
]

== OpenCV in practice

```rust
use imbuf_opencv::{ImbufAsOpencv, OpencvIntoImbuf};

let mat = imread("photo.png", IMREAD_COLOR)?;               // BGR, like always in OpenCV
let image: Image<[u8; 3], 1> = mat.into_imbuf_specific()?;  // no copy, still BGR
let view = image.as_opencv()?;                              // Mat view, no copy
```

#grid(
  columns: (1fr, 1fr),
  gutter: 0.8em,
  card(color: palette.green)[Owned `Mat`, `&Mat` and `&mut Mat`: lifetimes keep the buffer valid],
  card(color: palette.warm)[The pixels stay BGR: imbuf doesn't pretend to know the color],
)

#speaker-note[
  Back to the color slide: this is exactly the case where a color type would force a shuffle.
]
