# imbuf-color

Newtypes around [`imbuf`](https://crates.io/crates/imbuf) images, which name the color model
and the memory layout in the type, e.g. `InterleavedRgbImage` instead of `Image<[u8; 3], 1>`.

| Color model | Interleaved                               | Planar                          | Layout only known at runtime    |
| ----------- | ----------------------------------------- | ------------------------------- | ------------------------------- |
| Luma        | `LumaImage(Image<T, 1>)` (both layouts)   |                                 |                                 |
| Luma, alpha | `InterleavedLumaaImage(Image<[T; 2], 1>)` | `PlanarLumaaImage(Image<T, 2>)` | `LumaaImage(LayoutImage<T, 2>)` |
| RGB         | `InterleavedRgbImage(Image<[T; 3], 1>)`   | `PlanarRgbImage(Image<T, 3>)`   | `RgbImage(LayoutImage<T, 3>)`   |
| RGBA        | `InterleavedRgbaImage(Image<[T; 4], 1>)`  | `PlanarRgbaImage(Image<T, 4>)`  | `RgbaImage(LayoutImage<T, 4>)`  |
| BGR         | `InterleavedBgrImage(Image<[T; 3], 1>)`   | `PlanarBgrImage(Image<T, 3>)`   | `BgrImage(LayoutImage<T, 3>)`   |
| BGRA        | `InterleavedBgraImage(Image<[T; 4], 1>)`  | `PlanarBgraImage(Image<T, 4>)`  | `BgraImage(LayoutImage<T, 4>)`  |

## Component type

All types are generic over the type of a component `T: PixelTypePrimitive`, which defaults to
`u8` (e.g. `InterleavedRgbImage` is `InterleavedRgbImage<u8>`, `InterleavedRgbImage<u16>` has 16
bits per component). Rust only applies the default in type annotations, not when it infers the
type of an expression. So a conversion without other hints needs the type:
`InterleavedRgbImage::<u8>::try_from(dynamic)` or `let rgb: InterleavedRgbImage = dynamic.try_into()?`.

## No invariants

The color model only exists in the type, the newtypes don't check or enforce anything. They
implement `From` the wrapped image and back, `Deref`/`DerefMut` to it and have a public field.
So nothing prevents going from `InterleavedRgbImage` to `Image` to `InterleavedBgrImage`,
which reinterprets the pixels. `TryFrom<DynamicImage>` only checks the layout as well, as a
`DynamicImage` doesn't know its color model.

To convert the colors, use `From` between the color models instead, which swaps the red and
blue components (RGB(A) to BGR(A) and back, in all combinations of the interleaved and planar
layouts):

```rust
use std::num::NonZeroU32;
use imbuf::Image;
use imbuf_color::{InterleavedBgrImage, InterleavedRgbImage, PlanarBgrImage};

let image = Image::new_vec(vec![[1u8, 2, 3]], NonZeroU32::MIN, NonZeroU32::MIN).unwrap();
let rgb = InterleavedRgbImage::from(image);

// Reinterprets the pixels, the compiler doesn't help
let reinterpreted = InterleavedBgrImage::from(Image::from(rgb.clone()));
assert_eq!(reinterpreted.buffer(), &[[1, 2, 3]]);

// Swaps red and blue
let bgr = InterleavedBgrImage::from(rgb.clone());
assert_eq!(bgr.buffer(), &[[3, 2, 1]]);
let planar = PlanarBgrImage::from(rgb);
assert_eq!(planar.buffers(), [[3], [2], [1]]);
```

## Conversions

- Color models: `From` between RGB(A) and BGR(A). Planar channels are reordered without
  copying, interleaved pixels are swapped in place (copy-on-write). Changing the layout
  additionally transposes the pixels, see `ImageView::transpose`. The layout images
  (`RgbImage`, ...) keep their layout.
- Layouts: `From` between `RgbImage` and `InterleavedRgbImage`/`PlanarRgbImage` (same for the
  other color models with alpha). Converting into the other layout transposes the pixels, see
  `LayoutImage`.
- Alpha: `add_alpha(self, alpha: ImageChannel<T>)` on `LumaImage`, `PlanarRgbImage` and
  `PlanarBgrImage` appends the alpha channel without copying. It fails with `MixedImageSizes`,
  if the dimensions differ, and hands back both inputs. `remove_alpha(self)` on
  `PlanarLumaaImage`, `PlanarRgbaImage` and `PlanarBgraImage` splits it off again. Interleaved
  images have to be converted into planar ones first (which transposes the pixels).
- `TryFrom<DynamicImage>` and `Into<DynamicImage>` for all types.

## Why are there no borrowed versions with a lifetime?

The newtypes wrap owned images (`Image` is `ImageView<'static, _, _>`). Versions with a
lifetime (e.g. `InterleavedRgbImageView<'a>`) are not added yet because of
[rust-lang/rust#110338](https://github.com/rust-lang/rust/issues/110338): async functions and
blocks erase the lifetimes of the values held across an `.await`, so futures holding such
views can fail to be `Send` ("implementation of `Send` is not general enough"). To borrow,
use the `imbuf` types directly (e.g. `rgb.view()` through `Deref`).
