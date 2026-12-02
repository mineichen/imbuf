#import "../common.typ": *

= Data model

== Interleaved vs planar

#grid(
  columns: (1.45fr, 1fr),
  gutter: 1.6em,
  card(title: [Interleaved: 1 channel of `[u8; 3]`])[
    #v(0.2em)
    #for i in range(4) { cell(c0)[a#i] + cell(c1)[b#i] + cell(c2)[c#i] + h(0.1em) }
    #v(0.3em)
    `Image<[u8; 3], 1>`
  ],
  card(title: [Planar: 3 channels of `u8`], color: palette.cyan)[
    #v(0.2em)
    #for (n, color) in (("a", c0), ("b", c1), ("c", c2)) {
      for i in range(4) { cell(color)[#n#i] }
      v(-0.35em)
    }
    #v(0.5em)
    `Image<u8, 3>`
  ],
)

#v(0.4em)
Both are just dimensions: *channels* `N` (planar) and *elements per pixel* `[_; P]`
(interleaved). They can be combined, e.g. `Image<[u8; 2], 2>`, and `transpose()` converts
between them.

#speaker-note[
  2x2 image with three elements per pixel. Interleaved: one channel with [u8; 3] pixels.
  Planar: three channels, each with u8 pixels. Note the labels a, b, c: they are just elements.
]

== The type family

#table(
  columns: (auto, 1fr, 1fr),
  align: (x, y) => if x == 0 { horizon } else { left + horizon },
  table.header([], [typed], [dynamic]),
  table.hline(stroke: 0.5pt + palette.line),
  table.cell(rowspan: 2, text(weight: "semibold", fill: palette.muted)[borrowed]),
  [`ImageChannelView<'a, TP>`], [`DynamicImageChannelView<'a>`],
  [`ImageView<'a, T, N>`], [`DynamicImageView<'a>`],
  table.hline(stroke: 0.5pt + palette.line),
  table.cell(rowspan: 2, text(weight: "semibold", fill: palette.muted)[owned]),
  [`ImageChannel<TP>`], [`DynamicImageChannel`],
  [`Image<T, N>`], [`DynamicImage`],
)

- An image is an array of `N` channels with equal dimensions
- `'a`: borrowed buffer. The owned types are just type aliases:
  `type Image<T, N> = ImageView<'static, T, N>`
- Dynamic images know their layout only at runtime, e.g. after loading a file

#speaker-note[
  Each block has a channel (first row) and an image (second row).
  Owned means: owns or shares its buffer (Vec, Arc, Mat, ...).
]

== Invariants

#grid(
  columns: (1fr, 1fr),
  gutter: 1.2em,
  card(title: [`Image<T, N>` / `ImageView`])[
    - 1 to 255 channels: `Image<u8, 0>` doesn't compile (`const` check in all constructors)
    - All channels have the same width and height
    - Same primitive and elements per pixel: given by `T`
  ],
  card(title: [`DynamicImage` / `DynamicImageView`], color: palette.cyan)[
    - Always at least one channel: `from_channels(first, rest)`, and it only derefs to a slice
    - Channels may differ in type and size (`is_uniform()`)
    - Primitives are always `Pod`
  ],
)

#v(0.4em)
#card(color: palette.green)[
  Every channel: width and height $>= 1$ (`NonZeroU32`), buffer length $= w dot h dot P$.
  Checked once when it's created, so all other functions can rely on it.
]

#speaker-note[
  Because a dynamic image is never empty, helpers like into_mapped_channels return the first
  channel plus an iterator of the rest, without an Option to unwrap.
]

== Interop without copies

#align(center, diagram(
  spacing: (12em, 2.6em),
  node-inset: 0.55em,
  node-corner-radius: 6pt,
  edge-stroke: 0.9pt + palette.muted,
  typed-node((0, 0), [`ImageChannel<TP>`], <tc>),
  typed-node((1, 0), [`Image<T, N>`], <ti>),
  dynamic-node((0, 1), [`DynamicImageChannel`], <dc>),
  dynamic-node((1, 1), [`DynamicImage`], <di>),
  // Arrows in both directions are shifted apart, labels on the outer sides
  edge(<tc>, <ti>, "-|>", [`TryFrom<[_; N]>`], shift: 5pt, label-side: left),
  edge(<ti>, <tc>, "-|>", [`From`], shift: 5pt, label-side: left),
  edge(<tc>, <dc>, "-|>", [`From`], shift: 5pt, label-side: left),
  edge(<dc>, <tc>, "-|>", [`TryFrom`], shift: 5pt, label-side: left),
  edge(<ti>, <di>, "-|>", [`From`], shift: 5pt, label-side: left),
  edge(<di>, <ti>, "-|>", [`TryFrom`], shift: 5pt, label-side: left),
  edge(<dc>, <di>, "-|>", [`from_channels`], shift: 5pt, label-side: left),
  edge(<di>, <dc>, "-|>", [`into_iter`], shift: 5pt, label-side: left),
))

```rust
const ONE: NonZeroU32 = NonZeroU32::MIN;
let rgb: Image<u8, 3> = Image::new_vec(vec![1, 2, 3], ONE, ONE)?;
let alpha = ImageChannel::<u8>::new_vec(vec![255], ONE, ONE)?;
let (first, rest) = DynamicImage::from(rgb).into_mapped_channels(|c| c); // no unwrap needed
let rgba = DynamicImage::from_channels(first, rest.chain([alpha.into()])); // + alpha
let rgba: Image<u8, 4> = rgba.try_into()?;                       // checks the layout
```

#speaker-note[
  None of these conversions copies a pixel. TryFrom checks the layout (primitive, elements
  per pixel, number of channels and dimensions). TryFrom also exists for & and &mut of a
  dynamic image, giving a borrowed view.
]

== Your own image types

#card(title: [Encouraged: wrappers beside `Image<T, N>`], color: palette.green)[
  Compose channels, e.g. if they differ in type or size. Converted from and into
  `DynamicImageView`, they work with every loader and plugin.
]

```rust
pub struct LidarImageView<'a> {
    distance: ImageChannelView<'a, u16>,
    color: ImageChannelView<'a, [u8; 3]>, // different type, may even differ in size
}
impl<'a> TryFrom<DynamicImageView<'a>> for LidarImageView<'a> { /* 2 channels, try_into each */ }
impl<'a> From<LidarImageView<'a>> for DynamicImageView<'a> {
    fn from(lidar: LidarImageView<'a>) -> Self {
        DynamicImageView::from_channels(lidar.distance.into(), [lidar.color.into()])
    }
}
```

#speaker-note[
  `Image<T, N>` is only the most common shape: N channels of the same type and size.
  A wrapper documents the meaning of each channel and keeps full type safety,
  without copying a pixel.
]

== Copy-on-write and borrowed buffers

#grid(
  columns: (1fr, 1fr, 1fr),
  rows: 6.4em,
  gutter: 0.8em,
  card(title: [`make_mut()`], height: 100%)[Copies if needed, e.g. `&[u16]` #sym.arrow `Arc<[u16]>`],
  card(title: [`buffer_mut()`], color: palette.cyan, height: 100%)[`None` instead of copying],
  card(title: [Custom storage], color: palette.warm, height: 100%)[Picks how and where to copy, e.g. after a license check],
)

```rust
const TWO: NonZeroU32 = NonZeroU32::new(2).unwrap();
let data = [1u16, 2, 3, 4];
let mut image = ImageView::<u16, 1>::new_slice(&data, TWO, TWO)?; // borrows `data`
assert!(image.buffer_mut().is_none());                            // would need a copy
image.make_mut()[0][0] = 5;                    // copies into an Arc<[u16]>, `data` stays

let mut out = [0u8; 4];
let mut view = ImageView::<u8, 1>::new_slice_mut(&mut out, TWO, TWO)?;
view.make_mut()[0][0] = 5;                     // exclusive borrow: writes into `out`
```

#speaker-note[
  The image keeps its type and lifetime, only the storage behind the channel changes:
  a borrowed &[u16] is copied into an Arc<[u16]>, which is used from then on. A custom storage
  can do anything else, e.g. check a license before it allows a copy.
  new_slice_unwrap is a const fn, so images can also be built from constant data at compile time.
]
