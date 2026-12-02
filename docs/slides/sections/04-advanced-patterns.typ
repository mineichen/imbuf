#import "../common.typ": *

= Advanced patterns

== Custom storage

#align(center, diagram(
  spacing: (2.2em, 2.4em),
  node-inset: 0.6em,
  node-corner-radius: 6pt,
  edge-stroke: 0.9pt + palette.muted,
  typed-node((1.5, 0), [channel: `*ptr` + `&'static ImageChannelVTable`], <ch>),
  node((0, 1), [`Vec`], name: <vec>, stroke: 0.8pt + palette.line),
  node((1, 1), [`Arc`], name: <arc>, stroke: 0.8pt + palette.line),
  node((2, 1), [OpenCV `Mat`], name: <mat>, stroke: 0.8pt + palette.green),
  node((3, 1), [your storage], name: <own>, stroke: (paint: palette.warm, dash: "dashed", thickness: 0.8pt)),
  edge(<ch>, <vec>, "-|>"),
  edge(<ch>, <arc>, "-|>"),
  edge(<ch>, <mat>, "-|>"),
  edge(<ch>, <own>, "-|>"),
))

#v(0.3em)
- The vtable implements `clone`, `make_mut`, `try_make_mut` and `drop` for the storage
- `#[repr(C)]` with `"C-unwind"` functions: works across FFI and dynamic libraries
- Private fields and an ABI version: entries can be added without breaking older builds

#speaker-note[
  This is how imbuf-opencv shares the buffer of a Mat without copying:
  clone increments OpenCV's reference count, drop decrements it.
]

== Typed may be anything, dynamic is always `Pod`

#grid(
  columns: (1fr, 1fr),
  gutter: 1.2em,
  card(title: [Dynamic channel], color: palette.cyan)[
    Only knows *bit size and alignment* of its primitive, so it can be viewed as *any* `Pod`
    type with the same layout:
    #v(0.2em)
    `buffer::<u16>()`, `buffer::<[u8; 2]>()`, ...
  ],
  card(title: [Typed channel])[
    The type is fixed, so it may hold *non-Pod* primitives, e.g. `NonZeroU8` or a validated
    enum.
  ],
)

#pause
#v(0.4em)
- Only channels of `Pod` primitives may become dynamic
  (`From<ImageChannelView<TP>>` requires `TP::Primitive: Pod`)
- The safe constructors (`new_vec`, `new_slice`) require `Pod`

#speaker-note[
  If a non-Pod type could become dynamic, one could view it as u8 and write a 0 into a NonZeroU8.
  That's why the boundary is exactly there.
]

== When `unsafe` is needed

#grid(
  columns: (1.35fr, 1fr),
  gutter: 1.2em,
  table(
    columns: (auto, 1fr),
    table.header([API], [for]),
    table.hline(stroke: 0.5pt + palette.line),
    [`new_with_vtable`], [custom storage],
    [`from_raw_parts`], [dynamic channel over custom storage],
    [`new_*_flat_unchecked`], [owned non-Pod buffers],
    [`buffer_*unchecked`], [skip the layout check],
    [`unsafe impl Pod`], [custom primitives],
  ),
  [
    #card(color: palette.green)[Everyday use is *100% safe*. `unsafe` is only needed to *extend* imbuf.]
    #set text(size: 0.8em)
    ```rust
    #[repr(transparent)]
    #[derive(Clone, Copy)]
    struct Gray(u8);
    unsafe impl Zeroable for Gray {}
    unsafe impl Pod for Gray {}
    impl PixelTypePrimitive for Gray {
      const TYPE_HINT: [u8; 8] = *b"gray\0\0\0\0";
    }
    ```
  ],
)

== `'static` images and `Send` futures

Since imbuf 0.4, `Image<T, N>` is `ImageView<'static, T, N>`. Inside futures, the compiler
erases lifetimes, so an impl for `Image<T, N>` (only `'static`) can't be found there again:

```rust
trait Encode { type Bytes: Send; fn encode(self) -> Self::Bytes; }
impl Encode for Image<u8, 1> { type Bytes = Vec<u8>; /* ... */ }
async fn save<T: Encode>(image: T) { let bytes = image.encode(); ready(()).await; }
fn require_send<F: Send>(_: F) {}

require_send(async { save(image).await }); // error: `Encode` is not general enough
```

#pause
#card(title: [Workaround: a newtype without lifetime], color: palette.green)[
  `pub struct StaticImage(pub Image<u8, 1>);` #h(0.4em) `impl Encode for StaticImage`
  #v(0.1em)
  Tip: a color newtype like `BgrImage` (see the RGB slide) removes the lifetime as well.
]

#speaker-note[
  Reproduced with Rust 1.89, 1.98 and nightly (also with -Zhigher-ranked-assumptions).
  The nested future has to prove `Image<u8, 1>: Encode` again to know `T::Bytes`, but only sees
  `ImageView<'?, u8, 1>` with an erased lifetime.
  Tracking issue: rust-lang/rust#110338. It's not only Send: any generic code which needs
  the impl for the 'static image inside a future is affected.
  `Future<Output = StaticImage>` works, as the newtype has no lifetime to erase.
]

== Why `StaticImage` is not part of imbuf

#grid(
  columns: (1fr, 1fr),
  gutter: 1.2em,
  card(title: [A compiler limitation], color: palette.warm)[
    Tracked in #link("https://github.com/rust-lang/rust/issues/110338")[rust-lang/rust\#110338]:
    lifetime relations inside futures are erased, so bounds can't be proven. Once fixed,
    the wrapper is useless.
  ],
  card(title: [Cheap in your code], color: palette.green)[
    Three lines, deleted whenever you want. In imbuf it would stay forever, or its removal
    would be a breaking change.
  ],
)
