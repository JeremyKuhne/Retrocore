// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The mask of a color monitor's tube, which shows the picture in red, green and blue phosphors.
/// </summary>
internal enum PictureMask
{
    /// <summary>
    ///  Every screen pixel shows its color in full.
    /// </summary>
    None,

    /// <summary>
    ///  Unbroken stripes of phosphor from top to bottom.
    /// </summary>
    Grille,

    /// <summary>
    ///  Dots of phosphor in rows, each row half a triad along from the last.
    /// </summary>
    Shadow
}
