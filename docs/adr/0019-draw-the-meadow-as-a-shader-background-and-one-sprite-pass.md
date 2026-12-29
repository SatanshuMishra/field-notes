# Draw the meadow as a shader background and one sprite pass

Status: accepted

The meadow stuttered because one frame blended 8.3 to 9.9 window-sized layers on the GPU and held 75 MB of images at 1920x1080 and 281 MB at 3840x2160, so its cost grew with every pixel of the display while its Dart work stayed near 0.3 ms. The engine now draws a frame in two passes on Flutter's Canvas: one opaque background that a fragment shader draws from mask textures baked once for the land and the window, and one sprite pass over a single atlas, with light, sky, growth and season handed in as numbers so that a change to any of them bakes nothing. The same design on the low-level GPU package was rejected because that package is an early preview, pre-composed static images were rejected because the memory flood stays, and a fixed internal resolution was rejected because it softens a 4K display; the drawing layer sits behind a small internal interface so the GPU package can replace it later.

## Consequences

Nine reference renders drawn by the old code hold the plain meadow to a median difference of at most 1 and a 99.5th percentile of at most 6 of 255, and they are never regenerated from the engine. A frame may fill at most half the pixels and the engine may hold at most half the image memory measured before the rebuild. Never put a custom shader on the textured sprites: it costs a hidden pass the size of the atlas.
