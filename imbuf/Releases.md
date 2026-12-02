# 0.4.1

- Add `LayoutImageView<'a, T, N>` (owned: `LayoutImage<T, N>`), an enum of a planar `ImageView<'a, T, N>` and an interleaved `ImageView<'a, [T; N], 1>`, for images whose layout is only known at runtime. `From` both layouts is free, converting into an `ImageView` (`into_planar`/`into_interleaved` or `From`) transposes the pixels for the other layout. It converts into `DynamicImageView` with `From` and back with `TryFrom` (failing with `IncompatibleImageError`): a single channel becomes `Interleaved`, `N` channels `Planar`.
- Add `IncompatibleImage::new`, so conversions in other crates (e.g. `imbuf-color`) can hand back their input.

# 0.4.0

- Breaking: Converting a `DynamicImageView` into an `ImageView<T, CHANNELS>` (owned, `&` and `&mut`) fails, if the number of channels isn't exactly `CHANNELS`. Previously, additional channels were silently dropped (e.g. RGB from RGBA). Select the channels explicitly before the conversion instead.
- Breaking: Rename the error of owned image conversions from `IncompatibleImageError<TInput>` to `IncompatibleImage<TInput>`. It hands back the input in `image` and the cause in `error`, which is the new `IncompatibleImageError` enum (the name now refers to the cause). Owned channels return the new `IncompatibleChannel<TInput>` with the input in `channel` and the cause (`IncompatibleChannelError`) in `error`. Both don't implement `Error` anymore (the input doesn't have to be `Debug`): `into_error` returns the cause as `impl Error + Send + Sync + 'static` (e.g. for `map_err`), `Display` prints it (so `?` works for anything accepting `Display`, like `testresult`). Conversions of borrowed images/channels return the cause directly.
  - `TryFrom<DynamicImageView> for ImageView` and `TryFrom<DynamicImageChannelView> for ImageChannelView` drop the input and fail with the cause only (`IncompatibleImageError`/`IncompatibleChannelError`, which implement `Error`), so `?` works with e.g. `anyhow`. To get the input back, convert into `Result<ImageView, IncompatibleImage<DynamicImageView>>` (resp. `Result<ImageChannelView, IncompatibleChannel<DynamicImageChannelView>>`) with the new `From` impls instead (e.g. `let result: Result<Image<u8, 1>, IncompatibleImage<_>> = dynamic.into();`).
  - `TryFrom<[ImageChannelView; N]> for ImageView` fails with `IncompatibleImage<[ImageChannelView; N]>` (the orphan rule forbids `From<[_; N]> for Result<_, _>`).
  - `TryFrom<&DynamicImageView>`/`&mut` for `ImageView` fail with `IncompatibleImageError` instead of `IncompatibleImageError<&DynamicImage>`, `TryFrom<&DynamicImageChannelView>`/`&mut` for `&ImageChannelView` with `IncompatibleChannelError` instead of `()`.
  - Add the public, `#[non_exhaustive]` error types `IncompatibleImageError` (`Channel`, `MixedImageSizes`, `ChannelCount`), `IncompatibleChannelCount` (`expected`, `actual`), `IncompatibleChannelError` (`actual` and optional `required` `PixelLayout`, `target_pixel_type`) and `PixelLayout` (`elements`, `primitive_bit_size`, `primitive_alignment`). `IncompatibleChannelError::new` and `PixelLayout::new` let conversions in other crates (e.g. `imbuf-image`) report them. `DynamicImageChannelView::pixel_layout` returns the `PixelLayout` of a channel.
  - Add `DynamicImageView::ensure_single_channel`, which fails with `IncompatibleChannelCount` for planar images (e.g. for libraries, which only support interleaved images).
- Breaking: Channels and images have a lifetime `'a` for borrowed buffers, which is `'static` for owned buffers. Borrowed images can be created ad-hoc (e.g. from a slice of another library) without an owned `ImageChannel` to refer to.
  - Rename `ImageChannels<[T; N]>` to `ImageView<'a, T, N>`, which always contains `[ImageChannelView<'a, T>; N]`. `Image<T, N>` is an alias of `ImageView<'static, T, N>`.
  - `ImageChannel<TP>` is an alias of `ImageChannelView<'static, TP>`, `DynamicImageChannel` of `DynamicImageChannelView<'static>` and `DynamicImage` of `DynamicImageView<'static>`.
  - Remove `ImageRef`, `ImageMut` and `BorrowableImageChannel` with ImageView. `TryFrom<&mut DynamicImageView> for ImageView` and `ImageView::view_mut` create borrowed images, which write into the borrowed buffers.
  - Add `ImageChannelView::new_slice`/`new_slice_mut`, `ImageChannelView::view`/`view_mut` and the same methods on `ImageView`. Shared borrows copy the buffer on mutable access, exclusive borrows write into the borrowed buffer and copy it on `clone`.
  - `new_slice` is a `const fn`. The `const fn` `new_slice_unwrap` panics instead of returning an `InvalidLenError`, as a `Result` containing a channel can't be unwrapped in const contexts (channels have a destructor). It creates images from static data at compile time, e.g. `const IMAGE: Image<u8, 1> = Image::new_slice_unwrap(&[1, 2], NZ_2, NZ_1);` or inline `const { ImageChannel::new_slice_unwrap(&[1u16], NZ_1, NZ_1) }`, where an invalid length is a compile error.
  - The functions of `ImageChannelVTable` receive a `DynamicImageChannelView<'a>` and have to be generic over `'a` (e.g. `unsafe extern "C-unwind" fn clone<'a>(&DynamicImageChannelView<'a>) -> DynamicImageChannelView<'a>`).
  - `DynamicImageChannelView::from_raw_parts` and `ImageChannelView::new_with_vtable` create channels of any lifetime, whose buffer has to stay valid for `'a`.
- Breaking: `DynamicImageChannel` is a struct instead of an enum (`U8`, `U16`, `F32`). It only knows the size of its primitive in bits (`DynamicImageChannel::primitive_bit_size`, to allow sub-byte primitives like 1 bit in the future; currently always a multiple of 8) and its alignment in bytes (`DynamicImageChannel::primitive_alignment`), so its buffer can be viewed as any `bytemuck::Pod` primitive with the same size and alignment.
  - `DynamicImageChannel::buffer_flat::<T>` and `DynamicImageChannel::make_mut_flat::<T>` fail with `IncompatibleChannelError`, if the size or alignment of `T` doesn't match.
  - Add `DynamicImageChannel::buffer::<T>` (fails with `IncompatibleChannelError`, if `pixel_elements`, the size or the alignment don't match) and `unsafe DynamicImageChannel::buffer_unchecked::<T>`.
  - Add `DynamicImageChannel::try_cast`/`try_cast_mut`, which view the channel as `&ImageChannel<TP>`/`&mut ImageChannel<TP>` and fail with `IncompatibleChannelError`. They replace `ImageChannel<DynamicSize<_>>::try_cast`, which returned an `Option`.
  - `try_cast`, `try_cast_mut` and `TryFrom<DynamicImageChannel> for ImageChannel<TP>` (incl. `&`/`&mut`) check `pixel_elements`, the primitive size and the alignment.
  - Add `unsafe DynamicImageChannel::buffer_flat_unchecked::<T>` for callers which know the primitive.
  - `PartialEq` compares the bytes of the buffers (e.g. `NaN == NaN`, but `0.0 != -0.0` for `f32` channels).
  - `DynamicImage::is_uniform` compares the primitive size instead of the primitive type.
- Breaking: Remove `DynamicSize`, `RuntimePixelType` and `ImageChannel<DynamicSize<_>>`. Use `DynamicImageChannel` instead: `DynamicImageChannel::new_vec` takes a `Vec` of typed pixels (e.g. `Vec<[u8; 3]>`) instead of a flat `Vec` and `pixel_elements` like `ImageChannel::new_vec_dynamic`. For flat buffers with `pixel_elements` only known at runtime (like `ImageChannel::new_vec_dynamic`), use the new `DynamicImageChannel::new_vec_flat`. The new `unsafe DynamicImageChannel::new_vec_flat_unchecked`/`new_arc_flat_unchecked` skip the length check.
- Breaking: Rename `Image::buffer_flat_mut` to `make_mut_flat` and `ImageChannel::primitive_make_mut` to `make_mut_flat` to rise awareness of allocation and use same terminology
- Breaking: Conversions between `ImageChannel<TP>`/`Image<TP, N>` and `DynamicImageChannel`/`DynamicImage` require `TP::Primitive: bytemuck::Pod`.
- Breaking: `PixelTypePrimitive` is no longer sealed and has no methods, so custom primitives can be used. It requires `Copy` instead of `Clone` and the associated constant `TYPE_HINT: [u8; 8]`, the name of the primitive (e.g. `*b"u8\0\0\0\0\0\0"` for `u8`). The name ends at the first nul byte (or uses all 8 bytes without a terminator) and has to be valid UTF-8, which is checked at compile time. Primitives which are not `Pod` (e.g. a wrapper around `NonZeroU8`) work with `Image` and `ImageChannel`, but can't be converted into a `DynamicImage`. Zero sized primitives are rejected at compile time.
- Add `DynamicImageChannelView::type_hint`, which returns the `TYPE_HINT` of the primitive the vtable was created for as `&'static str` (e.g. `"u8"`). It's only a hint, as the buffer can be viewed as any `Pod` primitive with the same layout.
- Add `buffer_mut`, which returns the buffer only if it can be written without copying (in contrast to `make_mut`, which copies a shared buffer): `ImageChannelView::buffer_mut`/`buffer_flat_mut` and `ImageView::buffer_mut`/`buffer_flat_mut` (single channel) return an `Option`, `ImageView::buffers_mut` returns all channels or `None`. `DynamicImageChannelView::buffer_mut::<T>`/`buffer_flat_mut::<T>` and `DynamicImageView::buffer_mut::<T>`/`buffer_flat_mut::<T>` (single channel) return `Result<Option<_>, _>` and fail like `buffer::<T>`/`buffer_flat::<T>` (resp. `ensure_single_channel`). `None` means the buffer is shared (e.g. with a clone) or borrowed immutably (e.g. `ImageChannelView::new_slice`).
  - Breaking: `ImageChannelVTable::new` requires `try_make_mut` (see below), which `buffer_mut` relies on.
- Breaking: `PixelType` is sealed (primitives and arrays of primitives) and contains `Primitive` directly.
- Breaking: `ImageChannelVTable` is opaque (its fields are private) and created by the `const fn` `ImageChannelVTable::new::<T>(clone, make_mut, try_make_mut, drop)`, which derives the size and alignment of the primitive from `T`. `try_make_mut` is `make_mut` without copying: It returns, whether the buffer is exclusively owned by the channel afterwards (e.g. `false` for a shared or immutably borrowed buffer, which is always sound), so `buffer_mut` can return it. A `&'static` vtable can be created in a `const`, `static` or inline `const` block. Storages with a runtime primitive type (e.g. an `OpenCV` `Mat`) use one vtable per primitive. The vtable isn't generic over the primitive anymore. Its functions receive a `DynamicImageChannelView`, whose buffer is a `*const u8` (see `DynamicImageChannelView::raw_ptr`).
  - The `#[repr(C)]` vtable starts with an ABI version (currently `0`). Later versions only append entries, which have a default for vtables of older versions (e.g. created by a dylib, which uses an older version of `imbuf`), so entries can be added without breaking changes.
  - The vtable functions use the `"C-unwind"` ABI, so panics propagate instead of aborting.
  - Channels created by `clone`/`make_mut` have a vtable for the same primitive (or one with the same size and at least the same alignment), so every buffer of the channel is aligned for the primitive.
  - `clone` and `make_mut` have to keep the dimensions and `pixel_elements` of a channel, as typed views rely on them. Violations are undefined behavior; debug builds check them and panic. The byte size of a channel created by `DynamicImageChannelView::from_raw_parts` must not exceed `isize::MAX`.
- Breaking: Remove `UnsafeImageChannel`; add `unsafe DynamicImageChannelView::from_raw_parts`, which documents the invariants of a channel, and `raw_ptr`/`raw_data`/`raw_vtable` to access the raw parts, e.g. when implementing a vtable. `make_mut` implementations mutate a channel by assigning a new one (the old channel is dropped via its vtable).
  - Remove `UnsafeImageChannel::new_vec` and `UnsafeImageChannel::new_arc`. Use `DynamicImageChannel::new_vec` or `ImageChannel::new_vec`/`new_arc` instead.
- Add `DynamicImageView::try_cast`/`try_cast_mut::<T, CHANNELS>`, which view the image as `&ImageView<T, CHANNELS>`/`&mut ImageView<T, CHANNELS>` without copying (also as `TryFrom<&DynamicImageView>`/`&mut`), and `DynamicImageView::try_into_typed::<T, CHANNELS>`, which converts it like `TryFrom<DynamicImageView>`. They fail with `IncompatibleImageError`. `DynamicImageChannelView::try_into_typed::<TP>` does the same for channels.
- Add `DynamicImageChannelView::ensure_valid_flat_len(width, height, pixel_elements, buffer_len) -> Result<(), InvalidLenError>`, which checks that `width * height * pixel_elements` matches `buffer_len` and doesn't overflow `usize` (`InvalidLenError`: `Overflow` or `BufferMismatch { expected, actual }`), and `ensure_valid_len(width, height, buffer_len)` beside it, which checks `width * height` for buffers, which store one element per pixel. `DynamicImageChannelView::ensure_valid_bit_len(width, height, pixel_elements, primitive_bit_size) -> Result<(), OverflowBufferLenError>` checks that the size of the buffer (rounded up to whole bytes) doesn't exceed `isize::MAX` bytes. Use them to validate untrusted dimensions, e.g. before `DynamicImageChannelView::from_raw_parts`. In debug builds, `from_raw_parts` asserts that the calculation of the buffer size doesn't overflow. For images, `ImageView::ensure_valid_len(width, height, len)` checks `width * height * CHANNELS` (e.g. for `Image::new_vec`) and `ImageView::ensure_valid_flat_len(width, height, len)` checks `width * height * T::ELEMENTS * CHANNELS` (e.g. for `Image::new_vec_flat`).
- Breaking: Safe constructors return `Result<_, InvalidLenError>` instead of panicking, if the buffer length doesn't match the dimensions or their multiplication overflows `usize`. This affects `ImageChannel::new_vec`/`new_arc`, `ImageChannelView::new_slice`/`new_slice_mut`, `DynamicImageChannel::new_vec`, `Image::new_vec`/`new_vec_flat`/`new_arc` and `ImageView::new_slice`/`new_slice_mut`. `expected` and `actual` count the elements of the input (e.g. primitives for `Image::new_vec_flat`). Constructors from already valid images (`transpose`, `view`, `view_mut`) stay infallible. Unsafe constructors (`DynamicImageChannelView::from_raw_parts`, `ImageChannelView::new_with_vtable`, `DynamicImageChannel::new_vec_flat_unchecked`/`new_arc_flat_unchecked`) only check their invariants with `debug_assert!`.
- Add `DynamicImageChannel::new_vec_flat(data, width, height, pixel_elements)`, which creates a channel from a flat `Vec` of `Pod` primitives with `pixel_elements` primitives per pixel. It fails with `InvalidLenError`, if `width * height * pixel_elements` doesn't match `data.len()` or overflows `usize`.
- Fix: All constructors fail on overflowing dimension multiplications or sums, instead of comparing the buffer size against a wrapped value (in release builds, a too small buffer could be accepted, so the channel read out of bounds).
- Breaking: `ImageChannel::buffer`, `ImageChannel::buffer_flat` and `ImageChannel::buffer_flat_bytes` are no longer `const`. `ImageChannel::buffer_flat_bytes` requires `TP::Primitive: bytemuck::NoUninit`.
- Breaking: Remove the deprecated `external` module and the `image_0_25` feature. Use the `imbuf-image` crate instead.
- Breaking: Remove deprecated `RgbImageInterleaved`, `LumaImage`, `RgbaImageInterleaved`, `RgbImagePlanar` and `RgbaImagePlanar`
- Allow more pixel primitives from std (Support for i8, i16, u32, i32, u64, i64, usize, isize, f64)
- Fix: `TryFrom<&DynamicImageChannel> for &ImageChannel<TP>` (and `&mut`) bind the lifetime of the result to the input. Before, any lifetime could be returned.
- Add `ImageView::transpose`, which turns planar images (`Image<T, N>`) into interleaved ones (`Image<[T; N], 1>`) and vice versa. It transposes the buffer in place, if the image exclusively owns it (e.g. created by `Image::new_vec`), and copies the pixels otherwise. Primitives of std with 2 to 4 channels are shuffled with SIMD (runtime detection with the new dependency `fearless_simd`).
- Breaking: Remove `Image::from_planar`, `Image::from_planar_image`, `Image::from_flat_interleaved` and `Image::from_interleaved`, which copied the pixels. Use `ImageView::transpose` instead: Create the image in the layout of its buffer (e.g. `Image::<[u8; 3], 1>::new_vec`, or `ImageView::new_slice` to borrow it) and transpose it, which reuses an owned buffer. `from_planar`/`from_planar_image` read uninitialized memory for fewer channels than pixel elements and silently dropped surplus channels. The repetition of a single channel by `from_planar` (e.g. gray to RGB) has no replacement.
- Add `From<ImageChannelView<'a, T>> for ImageView<'a, T, 1>` (like `ImageView::from_channel`), as a single channel is always a valid image.
- Breaking: The MSRV is 1.89 (required by `fearless_simd`).
- Fix: `Image::new_vec_flat` and `ImageChannel::into_vec` deallocated with a wrong layout if the capacity wasn't a multiple of the pixel elements.
- Fix: `make_mut` on a shared channel of a multi channel `Image` with more than one pixel element panicked.

# 0.3.4

- Deprecate the `external` module (`image_0_25` integration). It now lives in the separate `imbuf-image` crate, which can be depended on directly.
  - The old API keeps working during migration.
  - `imbuf_image::ImbufAsImage::as_rust_image_dynamic` and `ImbufAsImageMut::as_rust_image_dynamic_mut` borrow an `imbuf` buffer as a `DynamicRefImage` / `DynamicRefImageMut` without copying.
- Add `Image<_, N>::first` / `first_mut` to borrow the single `ImageChannel` of all images (checked at compile time in all constructors).

# 0.3.3

- Add `ImageChannel<DynamicSize<_>>::new_vec_dynamic`

# 0.3.2

- Fix build with the `image_0_25` feature

# 0.3.1

- Impement `TryFrom<ImageChannel<DynamicSize<T>> for ImageChannel<T::Primitive>`
- Implement `Image<T, 1>::from_channel(ch: ImageChannel<T>) -> Self`

# 0.3.0

- Allow trying to cast `DynamicImageChannel<DynamicSize<T>>` to `DynamicImageChannel<T>`
- Breaking: Remove `From<&DynamicImage> for Image<T, N>`
- Implement `From<&DynamicImage> for ImageRef<&T, N>`
- Implement `From<&mut DynamicImage> for ImageRef<&mut T, N>`
- Change `Image` to a `ImageChannels` in order to support Images with shared or mutable `ImageChannel` (beside owned, which worked before)
- Add `Image`, `ImageRef` and `ImageMut` typedefs to `ImageChannels`
- Add `image_0_25::DynamicRefImage0_25`, which implements `TryFrom<Image<T,N>>`
- Implement `DynamicRefImage0_25::write_to` to encode a image
- Add `DynamicImage::len_nonzero`, which returns a `NonZeroUsize`
- Add `DynamicImage::is_uniform`, which returns true if all dimensions (width, height, pixel_elements) and datatype are equal
- Add `DynamicImage::mapped_channels`,`DynamicImage::mapped_channels_mut` and `DynamicImage::into_mapped_channels` to get channels without unwrapping the first from a iterator
- Add Into-Impls for all steps between `ImageChannel` -> `ImageChannel<DynamicSize<_>>` -> `DynamicImageChannel`

# 0.2.0

- Introduce ImageChannel, which represents 1 channel in a Image
- Add vtable per `ImageChannel` instead of per Image (Remove UnsafeImage, ImageVtable)
  - Move pixel size to the ImageChannelVTable instead of having it only in the typesystem.
- rename `Image::flat_buffer` to `Image::buffer_flat`
- Require T of `Image<T>` to be of type `PixelType` (only required `'static` before)

# 0.1.0

- Initial release with one vtable per image
- Support for DynamicImage
