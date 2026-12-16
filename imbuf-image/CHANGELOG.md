# 0.1.0

- Implement `ImbufAsImage`, `ImbufAsImageMut` and `ImbufIntoImage` for borrowed images
  (`imbuf::ImageView<'_, _, 1>` and `imbuf::DynamicImageView<'_>`, imbuf 0.4.0).
- Split the extension traits into infallible and fallible variants, replacing
  the `type Result<'a>` "infallible-or-`Result`" GAT, which cannot be reasoned
  about in generic code and makes third-party implementations harder:
  - `ImbufAsImage` / `ImbufAsImageMut` become infallible (implemented for
    typed `Image<T, 1>` sources and `image::DynamicImage`), returning the view
    directly.
  - Fallible borrows of `imbuf::DynamicImage` stay available through the
    `TryFrom<&imbuf::DynamicImage> for DynamicRefImage<'_>` impls (and the
    `Mut` variants).
  - `ImbufIntoImage` becomes infallible for typed sources; converting an
    `imbuf::DynamicImage` (fallible, and the orphan rule forbids a `TryFrom`
    impl) moves to a separate fallible trait.
- Replace the `Result<_, String>` of `ImageIntoImbuf::into_imbuf_specific` with
  a typed error that recovers the input `imbuf::DynamicImage`.
- Make `IncompatibleLayoutError` inspectable: public fields or a
  `#[non_exhaustive]` reason enum, consistent with `IntoImbufErrorReason`.
- Remove the unreachable `IncompatibleLayoutError { channels: None, pixel_elements: None }` error path for `image::DynamicImage` receivers (all 10 variants are supported).
- `load_from_memory` has no `tiff` feature anymore. Raw TIFF decoding moved to `imbuf-tiff`.
- Add `#[non_exhaustive]` to `DynamicRefImage` and `DynamicRefImageMut`: they
  mirror `image::DynamicImage`'s variants, so they grow whenever the `image`
  crate adds a pixel format.
