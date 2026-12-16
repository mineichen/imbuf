# 0.1.0

- Implement `ImbufAsOpencv` / `ImbufAsOpencvMut` for borrowed images and channels
  (`ImageView<'_, _, 1>`, `ImageChannelView<'_, _>`, `DynamicImageView<'_>`,
  `DynamicImageChannelView<'_>`, imbuf 0.4.0).
- Construct the channels for imported `Mat`s with the public
  `DynamicImageChannelView::from_raw_parts` (imbuf 0.4.0) instead of a `transmute` from
  raw parts. Requires the `imbuf` dependency 0.4.0.
- `into_imbuf_dynamic`/`into_imbuf_specific` reject `Mat`s, whose data isn't aligned for their
  depth (only possible for `Mat`s over external data), as imbuf requires aligned buffers.
- Add `ImbufAsOpencv` / `ImbufAsOpencvMut` for `imbuf::DynamicImageChannel`.
  Its depth is derived from the primitive size (8 bits: `CV_8U`, 16 bits:
  `CV_16U`, 32 bits: `CV_32F`).
- Check the layout of `cv::Mat` and `cv::UMatData` before reading their mirrored fields, and
  load the reference counts atomically with acquire ordering. Only `OpenCV` 4 is supported
  (checked at compile time). If the mirrored fields don't match their accessors, it panics.
- `OpencvIntoImbuf<'a>` has the lifetime of the resulting image and is implemented for
  `BoxedRef<'a, Mat>` and `&'a Mat` (the image borrows the buffer, mutable access copies it)
  and for `BoxedRefMut<'a, Mat>` and `&'a mut Mat` (the image writes into the buffer, clones
  copy it), besides the owned `Mat`.
- `as_opencv`/`as_opencv_mut` fail with `StsOutOfRange` for images, whose width or height
  exceeds `i32::MAX`. Previously, they wrapped to negative `Mat` sizes.
- `ImbufAsOpencvMut` for typed images requires `Pod` primitives, as `OpenCV` can write any value.
