# 0.1.0 (unreleased)

- New crate with newtypes for color models without invariants: `LumaImage`, and
  `Interleaved*Image`/`Planar*Image`/`*Image` (`LayoutImage`) for Lumaa, Rgb, Rgba, Bgr and Bgra.
  They are generic over the component type `T: PixelTypePrimitive`, which defaults to `u8`.
  They implement `From` the wrapped `imbuf` image and back, `Deref`/`DerefMut`, `TryFrom<DynamicImage>`
  and `Into<DynamicImage>`.
- `From` between RGB(A) and BGR(A) in all layout combinations swaps red and blue. No borrowed
  versions with lifetimes yet because of rust-lang/rust#110338.
- `add_alpha(self, alpha: ImageChannel<T>)` on `LumaImage`/`PlanarRgbImage`/`PlanarBgrImage`
  appends the alpha channel without copying and fails with
  `IncompatibleImage<(Self, ImageChannel<T>)>`, if the dimensions differ. `remove_alpha(self)`
  on the planar images with alpha splits it off again.
