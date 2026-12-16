# Breaking changes

Deferred breaking changes for the next breaking `imbuf` release (0.4.0).
Released and upcoming changes are listed in the `CHANGELOG.md` of each crate.

- (Candidate) Add an explicit method for taking the first `N` channels of a
  `DynamicImage`, as `TryFrom<DynamicImage> for Image<T, N>` requires an exact
  channel count now (e.g. taking RGB from RGBA).
- Add a method `try_extract_channel(&mut self, index: usize)` to DynamicImage, which fails 
  if it's the last channel && index=0 or if the index doesn't exist
