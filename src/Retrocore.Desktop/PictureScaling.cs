// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How the machine's picture is sized and scaled.
/// </summary>
internal enum PictureScaling
{
    /// <summary>
    ///  Each dot is a whole number of screen pixels.
    /// </summary>
    Sharp,

    /// <summary>
    ///  The picture fills the space, each screen pixel taking the nearest dot.
    /// </summary>
    Fit,

    /// <summary>
    ///  The picture has the shape a monitor of its time gave it (<see cref="PictureShape"/>), as large as fits with each
    ///  scan line a whole number of screen pixels, and dots even to within half a pixel (<see cref="PictureScaler"/>). Where
    ///  there is room for one pixel a line but not two, it is <see cref="Sharp"/>'s
    ///  if that fits.
    /// </summary>
    Authentic
}
