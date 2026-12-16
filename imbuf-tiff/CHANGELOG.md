# 0.1.1

- Add `load_from_memory_with`, which takes `LoadOptions` to load larger images. It has the fields and
  defaults of `tiff::decoder::Limits`: `decoding_buffer_size` (256 MiB), `ifd_value_size` (1 MiB)
  and `intermediate_buffer_size` (128 MiB). `load_from_memory` uses the defaults.

# 0.1.0

- New crate with `load_from_memory`, which decodes TIFFs with their raw samples (moved from the
  `tiff` feature of `imbuf-image`). Fails with `io::ErrorKind::Unsupported`, if the data isn't a
  TIFF or a page needs a conversion (e.g. CMYK, palette, 1 bit).
