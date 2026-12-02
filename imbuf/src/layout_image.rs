use std::num::NonZeroU32;

use bytemuck::Pod;

use crate::{DynamicImageView, ImageView, IncompatibleImageError, PixelTypePrimitive};

/// [`LayoutImageView`] which owns its buffers (or shares them with other owners)
pub type LayoutImage<T, const CHANNELS: usize> = LayoutImageView<'static, T, CHANNELS>;

/// Image with `CHANNELS` channels, whose memory layout (planar or interleaved) is only known at
/// runtime, e.g. to keep the layout of a decoded image until an algorithm requires a specific one.
///
/// Converting it into an [`ImageView`] of the same layout is free, the other layout transposes
/// the pixels (see [`ImageView::transpose`]). Use [`LayoutImageView::into_planar`],
/// [`LayoutImageView::into_interleaved`] or `From`/`Into`.
///
/// ```
/// use std::num::NonZeroU32;
/// use imbuf::{Image, LayoutImage};
///
/// let two = NonZeroU32::new(2).unwrap();
/// let planar = Image::<u8, 3>::new_vec(vec![1, 2, 3, 4, 5, 6], two, NonZeroU32::MIN).unwrap();
/// let image = LayoutImage::from(planar);
/// let interleaved: Image<[u8; 3], 1> = image.into();
/// assert_eq!(interleaved.buffer(), &[[1, 3, 5], [2, 4, 6]]);
/// ```
#[derive(Clone, PartialEq, Debug)]
pub enum LayoutImageView<'a, T: PixelTypePrimitive, const CHANNELS: usize> {
    /// One channel per component (memory: rrrrggggbbbb), e.g. `Image<u8, 3>` for RGB8
    Planar(ImageView<'a, T, CHANNELS>),
    /// A single channel with all components of a pixel next to each other (memory:
    /// rgbrgbrgbrgb), e.g. `Image<[u8; 3], 1>` for RGB8
    Interleaved(ImageView<'a, [T; CHANNELS], 1>),
}

impl<'a, T: PixelTypePrimitive, const CHANNELS: usize> LayoutImageView<'a, T, CHANNELS> {
    /// Free for [`LayoutImageView::Planar`], transposes [`LayoutImageView::Interleaved`] (see
    /// [`ImageView::transpose`])
    #[must_use]
    pub fn into_planar(self) -> ImageView<'a, T, CHANNELS> {
        match self {
            Self::Planar(image) => image,
            Self::Interleaved(image) => image.transpose(),
        }
    }

    /// Free for [`LayoutImageView::Interleaved`], transposes [`LayoutImageView::Planar`] (see
    /// [`ImageView::transpose`])
    ///
    /// # Panics
    /// If the planar channels have different numbers of pixels, see [`ImageView::transpose`]
    #[must_use]
    pub fn into_interleaved(self) -> ImageView<'a, [T; CHANNELS], 1> {
        match self {
            Self::Planar(image) => image.transpose(),
            Self::Interleaved(image) => image,
        }
    }

    #[must_use]
    pub fn width(&self) -> NonZeroU32 {
        self.dimensions().0
    }

    #[must_use]
    pub fn height(&self) -> NonZeroU32 {
        self.dimensions().1
    }

    #[must_use]
    pub fn dimensions(&self) -> (NonZeroU32, NonZeroU32) {
        match self {
            Self::Planar(image) => image.dimensions(),
            Self::Interleaved(image) => image.dimensions(),
        }
    }
}

impl<'a, T: PixelTypePrimitive, const CHANNELS: usize> From<ImageView<'a, T, CHANNELS>>
    for LayoutImageView<'a, T, CHANNELS>
{
    fn from(image: ImageView<'a, T, CHANNELS>) -> Self {
        Self::Planar(image)
    }
}

impl<'a, T: PixelTypePrimitive, const CHANNELS: usize> From<ImageView<'a, [T; CHANNELS], 1>>
    for LayoutImageView<'a, T, CHANNELS>
{
    fn from(image: ImageView<'a, [T; CHANNELS], 1>) -> Self {
        Self::Interleaved(image)
    }
}

/// See [`LayoutImageView::into_planar`]
impl<'a, T: PixelTypePrimitive, const CHANNELS: usize> From<LayoutImageView<'a, T, CHANNELS>>
    for ImageView<'a, T, CHANNELS>
{
    fn from(image: LayoutImageView<'a, T, CHANNELS>) -> Self {
        image.into_planar()
    }
}

/// See [`LayoutImageView::into_interleaved`]
impl<'a, T: PixelTypePrimitive, const CHANNELS: usize> From<LayoutImageView<'a, T, CHANNELS>>
    for ImageView<'a, [T; CHANNELS], 1>
{
    fn from(image: LayoutImageView<'a, T, CHANNELS>) -> Self {
        image.into_interleaved()
    }
}

impl<'a, T: PixelTypePrimitive + Pod, const CHANNELS: usize> From<LayoutImageView<'a, T, CHANNELS>>
    for DynamicImageView<'a>
{
    fn from(image: LayoutImageView<'a, T, CHANNELS>) -> Self {
        match image {
            LayoutImageView::Planar(image) => image.into(),
            LayoutImageView::Interleaved(image) => image.into(),
        }
    }
}

/// A single channel becomes [`LayoutImageView::Interleaved`], `CHANNELS` channels become
/// [`LayoutImageView::Planar`]. For `CHANNELS == 1`, both layouts are the same and the image
/// becomes `Planar`. Drops the input on failure.
impl<'a, T: PixelTypePrimitive + Pod, const CHANNELS: usize> TryFrom<DynamicImageView<'a>>
    for LayoutImageView<'a, T, CHANNELS>
{
    type Error = IncompatibleImageError;

    fn try_from(image: DynamicImageView<'a>) -> Result<Self, Self::Error> {
        if CHANNELS > 1 && image.len() == 1 {
            ImageView::<'a, [T; CHANNELS], 1>::try_from(image).map(LayoutImageView::Interleaved)
        } else {
            ImageView::<'a, T, CHANNELS>::try_from(image).map(LayoutImageView::Planar)
        }
    }
}

#[cfg(test)]
mod tests {
    use std::num::NonZeroU32;

    use assert_matches::assert_matches;
    use testresult::TestResult;

    use super::*;
    use crate::{DynamicImage, Image};

    const NZ_1: NonZeroU32 = NonZeroU32::MIN;
    const NZ_2: NonZeroU32 = NonZeroU32::new(2).unwrap();
    const PLANAR: Image<u8, 3> = Image::new_slice_unwrap(&[1, 2, 3, 4, 5, 6], NZ_2, NZ_1);
    const INTERLEAVED: Image<[u8; 3], 1> =
        Image::new_slice_unwrap(&[[1, 3, 5], [2, 4, 6]], NZ_2, NZ_1);

    #[test]
    fn into_same_layout_keeps_buffer() {
        let planar = LayoutImage::from(PLANAR);
        assert_matches!(&planar, LayoutImage::Planar(_));
        let buffer = PLANAR.buffers()[1].as_ptr();
        assert_eq!(planar.into_planar().buffers()[1].as_ptr(), buffer);

        let interleaved = LayoutImage::from(INTERLEAVED);
        assert_matches!(&interleaved, LayoutImage::Interleaved(_));
        let buffer = INTERLEAVED.buffer().as_ptr();
        assert_eq!(interleaved.into_interleaved().buffer().as_ptr(), buffer);
    }

    #[test]
    fn into_other_layout_transposes() {
        let interleaved: Image<[u8; 3], 1> = LayoutImage::from(PLANAR).into();
        assert_eq!(interleaved, INTERLEAVED);
        let planar: Image<u8, 3> = LayoutImage::from(INTERLEAVED).into();
        assert_eq!(planar, PLANAR);
    }

    #[test]
    fn dimensions_of_both_layouts() {
        for image in [LayoutImage::from(PLANAR), LayoutImage::from(INTERLEAVED)] {
            assert_eq!(image.dimensions(), (NZ_2, NZ_1));
            assert_eq!((image.width(), image.height()), (NZ_2, NZ_1));
        }
    }

    #[test]
    fn borrowed_layout_image() -> TestResult {
        let mut data = [1u8, 2, 3, 4];
        let view = ImageView::<u8, 2>::new_slice_mut(&mut data, NZ_2, NZ_1)?;
        let mut planar = LayoutImageView::from(view).into_planar();
        planar.make_mut()[1][0] = 5;
        drop(planar);
        assert_eq!(data, [1, 2, 5, 4]);
        Ok(())
    }

    #[test]
    fn dynamic_image_roundtrip_keeps_layout() -> TestResult {
        let planar = DynamicImage::from(LayoutImage::from(PLANAR));
        assert_eq!(planar.len(), 3);
        assert_eq!(LayoutImage::<u8, 3>::try_from(planar)?, PLANAR.into());

        let interleaved = DynamicImage::from(LayoutImage::from(INTERLEAVED));
        assert_eq!(interleaved.len(), 1);
        assert_eq!(
            LayoutImage::<u8, 3>::try_from(interleaved)?,
            INTERLEAVED.into()
        );
        Ok(())
    }

    #[test]
    fn single_channel_dynamic_image_is_planar() -> TestResult {
        let luma = const { Image::<u8, 1>::new_slice_unwrap(&[1, 2], NZ_2, NZ_1) };
        let image = LayoutImage::<u8, 1>::try_from(DynamicImage::from(luma.clone()))?;
        assert_eq!(image, LayoutImage::Planar(luma));
        Ok(())
    }

    #[test]
    fn incompatible_dynamic_image() {
        assert_matches!(
            LayoutImage::<u16, 3>::try_from(DynamicImage::from(PLANAR)),
            Err(IncompatibleImageError::Channel(_))
        );
        assert_matches!(
            LayoutImage::<u8, 2>::try_from(DynamicImage::from(PLANAR)),
            Err(IncompatibleImageError::ChannelCount(_))
        );
        assert_matches!(
            LayoutImage::<u8, 2>::try_from(DynamicImage::from(INTERLEAVED)),
            Err(IncompatibleImageError::Channel(_))
        );
    }

    #[test]
    fn debug_shows_layout() {
        let debug = format!("{:?}", LayoutImage::from(INTERLEAVED));
        assert!(debug.starts_with("Interleaved(Image {"), "{debug}");
    }
}
