use imbuf::{Image, LayoutImage};

use crate::macros::{color_image, layout_conversions};

color_image! {
    /// Grayscale image. With a single channel, the planar and interleaved layouts are the same.
    LumaImage<T>(Image<T, 1>)
}

color_image! {
    /// Interleaved grayscale image with alpha (memory: lalala)
    InterleavedLumaaImage<T>(Image<[T; 2], 1>)
}

color_image! {
    /// Planar grayscale image with alpha (memory: lllaaa)
    PlanarLumaaImage<T>(Image<T, 2>)
}

color_image! {
    /// Grayscale image with alpha, whose layout (interleaved or planar) is only known at runtime
    LumaaImage<T>(LayoutImage<T, 2>)
}

layout_conversions!(LumaaImage, InterleavedLumaaImage, PlanarLumaaImage);

#[cfg(test)]
mod tests {
    use std::num::NonZeroU32;

    use assert_matches::assert_matches;
    use imbuf::{DynamicImage, IncompatibleImageError};
    use testresult::TestResult;

    use super::*;

    const NZ_1: NonZeroU32 = NonZeroU32::MIN;
    const NZ_2: NonZeroU32 = NonZeroU32::new(2).unwrap();

    #[test]
    fn luma_dynamic_image_roundtrip() -> TestResult {
        let luma = LumaImage(Image::new_vec(vec![1u8, 2], NZ_2, NZ_1)?);
        let dynamic = DynamicImage::from(luma.clone());
        assert_matches!(
            InterleavedLumaaImage::<u8>::try_from(dynamic.clone()),
            Err(IncompatibleImageError::Channel(_))
        );
        assert_eq!(LumaImage::try_from(dynamic)?, luma);
        Ok(())
    }

    #[test]
    fn lumaa_layout_conversions() -> TestResult {
        let interleaved = InterleavedLumaaImage(Image::new_vec(vec![[1, 2], [3, 4]], NZ_2, NZ_1)?);
        let layout = LumaaImage::try_from(DynamicImage::from(interleaved.clone()))?;
        assert_matches!(layout.0, LayoutImage::Interleaved(_));
        let planar = PlanarLumaaImage::from(layout);
        assert_eq!(planar.buffers(), [[1, 3], [2, 4]]);
        assert_eq!(
            InterleavedLumaaImage::from(LumaaImage::from(planar)),
            interleaved
        );
        Ok(())
    }
}
