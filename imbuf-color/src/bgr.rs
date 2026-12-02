use imbuf::{Image, LayoutImage};

use crate::macros::{color_image, layout_conversions};

color_image! {
    /// Interleaved BGR image (memory: bgrbgrbgr), e.g. the default of `OpenCV`
    InterleavedBgrImage<T>(Image<[T; 3], 1>)
}

color_image! {
    /// Planar BGR image (memory: bbbgggrrr)
    PlanarBgrImage<T>(Image<T, 3>)
}

color_image! {
    /// BGR image, whose layout (interleaved or planar) is only known at runtime
    BgrImage<T>(LayoutImage<T, 3>)
}

layout_conversions!(BgrImage, InterleavedBgrImage, PlanarBgrImage);

color_image! {
    /// Interleaved BGRA image (memory: bgrabgrabgra)
    InterleavedBgraImage<T>(Image<[T; 4], 1>)
}

color_image! {
    /// Planar BGRA image (memory: bbbgggrrraaa)
    PlanarBgraImage<T>(Image<T, 4>)
}

color_image! {
    /// BGRA image, whose layout (interleaved or planar) is only known at runtime
    BgraImage<T>(LayoutImage<T, 4>)
}

layout_conversions!(BgraImage, InterleavedBgraImage, PlanarBgraImage);

#[cfg(test)]
mod tests {
    use std::num::NonZeroU32;

    use imbuf::DynamicImage;
    use testresult::TestResult;

    use super::*;
    use crate::InterleavedRgbImage;

    const NZ_1: NonZeroU32 = NonZeroU32::MIN;
    const NZ_2: NonZeroU32 = NonZeroU32::new(2).unwrap();

    /// The color model only exists in the type, so the compiler doesn't prevent reinterpreting
    /// the pixels. `From<InterleavedRgbImage>` swaps the components instead.
    #[test]
    fn reinterpret_rgb_as_bgr() -> TestResult {
        let rgb = InterleavedRgbImage(Image::new_vec(vec![[1u8, 2, 3]], NZ_1, NZ_1)?);
        let bgr = InterleavedBgrImage(rgb.clone().0);
        assert_eq!(bgr.buffer(), &[[1, 2, 3]]);
        let bgr = InterleavedBgrImage::<u8>::try_from(DynamicImage::from(rgb))?;
        assert_eq!(bgr.buffer(), &[[1, 2, 3]]);
        Ok(())
    }

    #[test]
    fn bgra_layout_conversions() -> TestResult {
        let planar = PlanarBgraImage(Image::new_vec((1u8..=8).collect(), NZ_2, NZ_1)?);
        let interleaved = InterleavedBgraImage::from(BgraImage::from(planar.clone()));
        assert_eq!(interleaved.buffer(), &[[1, 3, 5, 7], [2, 4, 6, 8]]);
        assert_eq!(PlanarBgraImage::from(BgraImage::from(interleaved)), planar);
        Ok(())
    }
}
