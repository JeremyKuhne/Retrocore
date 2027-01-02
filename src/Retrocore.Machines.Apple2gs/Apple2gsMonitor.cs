// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The monitor the Apple IIgs's video is shown on.
/// </summary>
public enum Apple2gsMonitor
{
    /// <summary>
    ///  The RGB monitor: each pixel in its own color.
    /// </summary>
    Rgb,

    /// <summary>
    ///  As <see cref="Rgb"/>, but Super Hi-Res's fine stripes and dots are the solid colors they stand for, and all else
    ///  is as sharp. It is a choice of this model's and not what the composite output gives, which is
    ///  <see cref="Television"/>.
    /// </summary>
    Blended,

    /// <summary>
    ///  A color television on the composite output.
    /// </summary>
    Television
}
