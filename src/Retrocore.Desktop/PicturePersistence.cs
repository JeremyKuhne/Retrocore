// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How the machine's picture lingers (<see cref="PictureAfterglow"/>).
/// </summary>
internal enum PicturePersistence
{
    /// <summary>
    ///  Each frame replaces the last.
    /// </summary>
    None,

    /// <summary>
    ///  What changes back and forth every frame shows as the steady mix the eye makes of it.
    /// </summary>
    Steady,

    /// <summary>
    ///  As <see cref="Steady"/>, and what goes dark fades as a P1 phosphor does, over about three frames.
    /// </summary>
    Short,

    /// <summary>
    ///  As <see cref="Steady"/>, and what goes dark fades as a P39 phosphor does, over most of a second.
    /// </summary>
    Long
}
