// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple3;

/// <summary>
///  The monitor the Apple III's video is shown on.
/// </summary>
public enum Apple3Monitor
{
    /// <summary>
    ///  A color monitor: the III's colors, and in Apple II emulation each lone hi-res dot in the color of its place.
    /// </summary>
    Color,

    /// <summary>
    ///  A composite color monitor that tells fine detail from color: as <see cref="Color"/>, but patterns of hi-res dots
    ///  in Apple II emulation that go on for a few cycles of the color subcarrier are solid colors.
    /// </summary>
    Composite,

    /// <summary>
    ///  A color television of the time on the color composite output, which takes all fine detail for color on lines with
    ///  a color burst.
    /// </summary>
    Television,

    /// <summary>
    ///  A monochrome monitor on the black and white output: each color is a gray, by its number, and every dot of Apple II
    ///  emulation's hi-res is sharp.
    /// </summary>
    Monochrome
}
