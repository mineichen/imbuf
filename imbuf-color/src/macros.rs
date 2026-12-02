/// Defines a newtype around the image type `$inner` without any invariants: `From` in both
/// directions, `Deref`/`DerefMut` to `$inner` and the conversions from and into `DynamicImage`.
/// The component type `$t` defaults to `u8`.
macro_rules! color_image {
    ($(#[$attr:meta])* $name:ident<$t:ident>($inner:ty)) => {
        $(#[$attr])*
        #[derive(Clone, Debug, PartialEq)]
        pub struct $name<$t: ::imbuf::PixelTypePrimitive = u8>(pub $inner);

        impl<$t: ::imbuf::PixelTypePrimitive> From<$inner> for $name<$t> {
            fn from(image: $inner) -> Self {
                Self(image)
            }
        }

        impl<$t: ::imbuf::PixelTypePrimitive> From<$name<$t>> for $inner {
            fn from(image: $name<$t>) -> Self {
                image.0
            }
        }

        impl<$t: ::imbuf::PixelTypePrimitive> ::std::ops::Deref for $name<$t> {
            type Target = $inner;

            fn deref(&self) -> &Self::Target {
                &self.0
            }
        }

        impl<$t: ::imbuf::PixelTypePrimitive> ::std::ops::DerefMut for $name<$t> {
            fn deref_mut(&mut self) -> &mut Self::Target {
                &mut self.0
            }
        }

        /// Only checks the layout, as a `DynamicImage` doesn't know its color model
        impl<$t: ::imbuf::PixelTypePrimitive + ::bytemuck::Pod> TryFrom<::imbuf::DynamicImage>
            for $name<$t>
        {
            type Error = ::imbuf::IncompatibleImageError;

            fn try_from(image: ::imbuf::DynamicImage) -> Result<Self, Self::Error> {
                <$inner>::try_from(image).map(Self)
            }
        }

        impl<$t: ::imbuf::PixelTypePrimitive + ::bytemuck::Pod> From<$name<$t>>
            for ::imbuf::DynamicImage
        {
            fn from(image: $name<$t>) -> Self {
                image.0.into()
            }
        }
    };
}

/// Conversions between the newtype of a `LayoutImage` and the newtypes of its interleaved and
/// planar layout: `layout_conversions!(Layout, Interleaved, Planar)`
macro_rules! layout_conversions {
    ($layout:ident, $interleaved:ident, $planar:ident) => {
        impl<T: ::imbuf::PixelTypePrimitive> From<$interleaved<T>> for $layout<T> {
            fn from(image: $interleaved<T>) -> Self {
                Self(image.0.into())
            }
        }

        impl<T: ::imbuf::PixelTypePrimitive> From<$planar<T>> for $layout<T> {
            fn from(image: $planar<T>) -> Self {
                Self(image.0.into())
            }
        }

        /// Transposes planar images, see `LayoutImageView::into_interleaved`
        impl<T: ::imbuf::PixelTypePrimitive> From<$layout<T>> for $interleaved<T> {
            fn from(image: $layout<T>) -> Self {
                Self(image.0.into_interleaved())
            }
        }

        /// Transposes interleaved images, see `LayoutImageView::into_planar`
        impl<T: ::imbuf::PixelTypePrimitive> From<$layout<T>> for $planar<T> {
            fn from(image: $layout<T>) -> Self {
                Self(image.0.into_planar())
            }
        }
    };
}

pub(crate) use color_image;
pub(crate) use layout_conversions;
