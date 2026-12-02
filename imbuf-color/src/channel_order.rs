//! Conversions between RGB(A) and BGR(A), which swap the red and blue components. Planar
//! channels are reordered without copying, interleaved pixels are swapped in place (copying the
//! buffer first, if it's shared or borrowed, see `ImageView::make_mut`). Changing the layout
//! additionally transposes the pixels (see `ImageView::transpose`).

use imbuf::{Image, LayoutImage, PixelTypePrimitive};

use crate::{
    BgrImage, BgraImage, InterleavedBgrImage, InterleavedBgraImage, InterleavedRgbImage,
    InterleavedRgbaImage, PlanarBgrImage, PlanarBgraImage, PlanarRgbImage, PlanarRgbaImage,
    RgbImage, RgbaImage,
};

fn swap_interleaved<T: PixelTypePrimitive, const N: usize>(
    mut image: Image<[T; N], 1>,
) -> Image<[T; N], 1> {
    let [pixels] = image.make_mut();
    for pixel in pixels {
        pixel.swap(0, 2);
    }
    image
}

/// # Panics
/// If the channels have different dimensions (e.g. after replacing one with
/// `ImageView::first_mut`), like `ImageView::transpose`
fn swap_planar<T: PixelTypePrimitive, const N: usize>(image: Image<T, N>) -> Image<T, N> {
    let mut channels = image.into_channels();
    channels.swap(0, 2);
    Image::try_from(channels).expect("The channels of an image have the same dimensions")
}

fn swap_layout<T: PixelTypePrimitive, const N: usize>(
    image: LayoutImage<T, N>,
) -> LayoutImage<T, N> {
    match image {
        LayoutImage::Planar(image) => LayoutImage::Planar(swap_planar(image)),
        LayoutImage::Interleaved(image) => LayoutImage::Interleaved(swap_interleaved(image)),
    }
}

macro_rules! swap_red_blue {
    ($interleaved:ident, $planar:ident, $layout:ident
        => $to_interleaved:ident, $to_planar:ident, $to_layout:ident) => {
        impl<T: PixelTypePrimitive> From<$interleaved<T>> for $to_interleaved<T> {
            fn from(image: $interleaved<T>) -> Self {
                Self(swap_interleaved(image.0))
            }
        }

        impl<T: PixelTypePrimitive> From<$interleaved<T>> for $to_planar<T> {
            fn from(image: $interleaved<T>) -> Self {
                Self(swap_planar(image.0.transpose()))
            }
        }

        impl<T: PixelTypePrimitive> From<$planar<T>> for $to_interleaved<T> {
            fn from(image: $planar<T>) -> Self {
                Self(swap_interleaved(image.0.transpose()))
            }
        }

        impl<T: PixelTypePrimitive> From<$planar<T>> for $to_planar<T> {
            fn from(image: $planar<T>) -> Self {
                Self(swap_planar(image.0))
            }
        }

        /// Keeps the layout
        impl<T: PixelTypePrimitive> From<$layout<T>> for $to_layout<T> {
            fn from(image: $layout<T>) -> Self {
                Self(swap_layout(image.0))
            }
        }
    };
}

swap_red_blue!(InterleavedRgbImage, PlanarRgbImage, RgbImage
    => InterleavedBgrImage, PlanarBgrImage, BgrImage);
swap_red_blue!(InterleavedBgrImage, PlanarBgrImage, BgrImage
    => InterleavedRgbImage, PlanarRgbImage, RgbImage);
swap_red_blue!(InterleavedRgbaImage, PlanarRgbaImage, RgbaImage
    => InterleavedBgraImage, PlanarBgraImage, BgraImage);
swap_red_blue!(InterleavedBgraImage, PlanarBgraImage, BgraImage
    => InterleavedRgbaImage, PlanarRgbaImage, RgbaImage);

#[cfg(test)]
mod tests {
    use std::num::NonZeroU32;

    use testresult::TestResult;

    use super::*;

    const NZ_1: NonZeroU32 = NonZeroU32::MIN;
    const NZ_2: NonZeroU32 = NonZeroU32::new(2).unwrap();

    const INTERLEAVED_RGB: InterleavedRgbImage =
        InterleavedRgbImage(Image::new_slice_unwrap(&[[1, 2, 3], [4, 5, 6]], NZ_2, NZ_1));
    const PLANAR_RGB: PlanarRgbImage =
        PlanarRgbImage(Image::new_slice_unwrap(&[1, 4, 2, 5, 3, 6], NZ_2, NZ_1));

    #[test]
    fn interleaved_rgb_into_bgr() -> TestResult {
        let bgr = InterleavedBgrImage::from(INTERLEAVED_RGB);
        assert_eq!(bgr.buffer(), &[[3, 2, 1], [6, 5, 4]]);
        assert_eq!(
            INTERLEAVED_RGB.buffer(),
            &[[1, 2, 3], [4, 5, 6]],
            "The borrowed buffer is copied"
        );

        let owned = Image::new_vec(INTERLEAVED_RGB.buffer().to_vec(), NZ_2, NZ_1)?;
        let ptr = owned.buffer().as_ptr();
        let bgr = InterleavedBgrImage::from(InterleavedRgbImage(owned));
        assert_eq!(
            bgr.buffer().as_ptr(),
            ptr,
            "An owned buffer is swapped in place"
        );

        let planar = PlanarBgrImage::from(INTERLEAVED_RGB);
        assert_eq!(planar.buffers(), [[3, 6], [2, 5], [1, 4]]);
        Ok(())
    }

    #[test]
    fn planar_rgb_into_bgr() {
        let red = PLANAR_RGB.buffers()[0].as_ptr();
        let bgr = PlanarBgrImage::from(PLANAR_RGB);
        assert_eq!(bgr.buffers(), [[3, 6], [2, 5], [1, 4]]);
        assert_eq!(bgr.buffers()[2].as_ptr(), red, "Reorders the channels");

        let interleaved = InterleavedBgrImage::from(PLANAR_RGB);
        assert_eq!(interleaved.buffer(), &[[3, 2, 1], [6, 5, 4]]);
    }

    #[test]
    fn bgr_into_rgb() {
        let interleaved = InterleavedBgrImage::from(INTERLEAVED_RGB);
        assert_eq!(
            InterleavedRgbImage::from(interleaved.clone()),
            INTERLEAVED_RGB
        );
        assert_eq!(PlanarRgbImage::from(interleaved), PLANAR_RGB);

        let planar = PlanarBgrImage::from(PLANAR_RGB);
        assert_eq!(PlanarRgbImage::from(planar.clone()), PLANAR_RGB);
        assert_eq!(InterleavedRgbImage::from(planar), INTERLEAVED_RGB);
    }

    #[test]
    fn layout_images_keep_layout() {
        let interleaved = BgrImage::from(RgbImage::from(INTERLEAVED_RGB));
        assert_eq!(
            interleaved,
            InterleavedBgrImage::from(INTERLEAVED_RGB).into()
        );
        assert_eq!(RgbImage::from(interleaved), INTERLEAVED_RGB.into());

        let planar = BgrImage::from(RgbImage::from(PLANAR_RGB));
        assert_eq!(planar, PlanarBgrImage::from(PLANAR_RGB).into());
        assert_eq!(RgbImage::from(planar), PLANAR_RGB.into());
    }

    #[test]
    fn rgba_into_bgra_keeps_alpha() -> TestResult {
        let rgba = InterleavedRgbaImage(Image::new_vec(vec![[1u8, 2, 3, 4]], NZ_1, NZ_1)?);
        let bgra = InterleavedBgraImage::from(rgba.clone());
        assert_eq!(bgra.buffer(), &[[3, 2, 1, 4]]);
        assert_eq!(
            PlanarBgraImage::from(rgba.clone()).buffers(),
            [[3], [2], [1], [4]]
        );

        let planar = PlanarRgbaImage::from(RgbaImage::from(rgba.clone()));
        assert_eq!(
            PlanarBgraImage::from(planar.clone()).buffers(),
            [[3], [2], [1], [4]]
        );
        assert_eq!(InterleavedBgraImage::from(planar), bgra);
        assert_eq!(
            InterleavedRgbaImage::from(RgbaImage::from(BgraImage::from(bgra))),
            rgba
        );
        Ok(())
    }
}
