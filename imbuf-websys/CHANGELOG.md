# 0.1.0

- New crate with an async `load_from_memory`, which decodes images with the browser
  (`createImageBitmap` and `OffscreenCanvas`) into `Image<[u8; 4], 1>` and fails with the thrown `JsValue`.
