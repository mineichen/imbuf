use imbuf::{Image, LayoutImage};

use crate::macros::{color_image, layout_conversions};

color_image! {
    /// Interleaved RGB image (memory: rgbrgbrgb)
    InterleavedRgbImage<T>(Image<[T; 3], 1>)
}

color_image! {
    /// Planar RGB image (memory: rrrgggbbb)
    PlanarRgbImage<T>(Image<T, 3>)
}

color_image! {
    /// RGB image, whose layout (interleaved or planar) is only known at runtime
    RgbImage<T>(LayoutImage<T, 3>)
}

layout_conversions!(RgbImage, InterleavedRgbImage, PlanarRgbImage);

color_image! {
    /// Interleaved RGBA image (memory: rgbargbargba)
    InterleavedRgbaImage<T>(Image<[T; 4], 1>)
}

color_image! {
    /// Planar RGBA image (memory: rrrgggbbbaaa)
    PlanarRgbaImage<T>(Image<T, 4>)
}

color_image! {
    /// RGBA image, whose layout (interleaved or planar) is only known at runtime
    RgbaImage<T>(LayoutImage<T, 4>)
}

layout_conversions!(RgbaImage, InterleavedRgbaImage, PlanarRgbaImage);

#[cfg(test)]
mod tests {
    use std::num::NonZeroU32;

    use assert_matches::assert_matches;
    use imbuf::{DynamicImage, IncompatibleImageError};
    use testresult::TestResult;

    use super::*;

    const NZ_1: NonZeroU32 = NonZeroU32::MIN;
    const NZ_2: NonZeroU32 = NonZeroU32::new(2).unwrap();
    const INTERLEAVED: Image<[u8; 3], 1> =
        Image::new_slice_unwrap(&[[1, 3, 5], [2, 4, 6]], NZ_2, NZ_1);
    const PLANAR: Image<u8, 3> = Image::new_slice_unwrap(&[1, 2, 3, 4, 5, 6], NZ_2, NZ_1);

    #[test]
    fn newtype_converts_from_and_into_image() {
        let rgb = InterleavedRgbImage::from(INTERLEAVED);
        assert_eq!(rgb.buffer(), INTERLEAVED.buffer(), "Deref");
        assert_eq!(Image::from(rgb), INTERLEAVED);
    }

    #[test]
    fn deref_mut_writes_into_image() {
        let mut rgb = PlanarRgbImage(PLANAR);
        rgb.make_mut()[2][1] = 7;
        assert_eq!(rgb.0.buffers(), [[1, 2], [3, 4], [5, 7]]);
    }

    #[test]
    fn dynamic_image_roundtrip() -> TestResult {
        let dynamic = DynamicImage::from(InterleavedRgbaImage(Image::new_vec(
            vec![[1u8, 2, 3, 4]],
            NZ_1,
            NZ_1,
        )?));
        let rgba = InterleavedRgbaImage::<u8>::try_from(dynamic)?;
        assert_eq!(rgba.buffer(), &[[1, 2, 3, 4]]);
        Ok(())
    }

    #[test]
    fn dynamic_image_with_other_layout_fails() {
        assert_matches!(
            PlanarRgbImage::<u8>::try_from(DynamicImage::from(INTERLEAVED)),
            Err(IncompatibleImageError::ChannelCount(_))
        );
        assert_matches!(
            InterleavedRgbaImage::<u8>::try_from(DynamicImage::from(INTERLEAVED)),
            Err(IncompatibleImageError::Channel(_))
        );
    }

    #[test]
    fn layout_image_from_dynamic_image_keeps_layout() -> TestResult {
        let interleaved = RgbImage::<u8>::try_from(DynamicImage::from(INTERLEAVED))?;
        assert_matches!(interleaved.0, LayoutImage::Interleaved(_));
        let planar = RgbImage::<u8>::try_from(DynamicImage::from(PLANAR))?;
        assert_matches!(planar.0, LayoutImage::Planar(_));
        assert_eq!(DynamicImage::from(planar), DynamicImage::from(PLANAR));
        Ok(())
    }

    #[test]
    fn layout_image_into_both_layouts() {
        let from_interleaved = RgbImage::from(InterleavedRgbImage(INTERLEAVED));
        assert_eq!(from_interleaved.dimensions(), (NZ_2, NZ_1), "Deref");
        assert_eq!(
            PlanarRgbImage::from(from_interleaved.clone()),
            PlanarRgbImage(PLANAR)
        );
        assert_eq!(
            InterleavedRgbImage::from(from_interleaved),
            InterleavedRgbImage(INTERLEAVED)
        );

        let from_planar = RgbImage::from(PlanarRgbImage(PLANAR));
        assert_eq!(
            InterleavedRgbImage::from(from_planar.clone()),
            InterleavedRgbImage(INTERLEAVED)
        );
        assert_eq!(PlanarRgbImage::from(from_planar), PlanarRgbImage(PLANAR));
    }

    #[test]
    fn f32_dynamic_image_roundtrip() -> TestResult {
        let planar = PlanarRgbImage(Image::new_vec(vec![0.5f32, 1.0, 1.5], NZ_1, NZ_1)?);
        let dynamic = DynamicImage::from(RgbImage::from(planar.clone()));
        assert_matches!(
            RgbImage::<u8>::try_from(dynamic.clone()),
            Err(IncompatibleImageError::Channel(_))
        );
        let rgb: RgbImage<f32> = dynamic.try_into()?;
        assert_eq!(PlanarRgbImage::from(rgb), planar);
        Ok(())
    }
}
