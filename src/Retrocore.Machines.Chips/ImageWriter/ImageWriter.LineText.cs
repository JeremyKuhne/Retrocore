// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    /// <summary>
    ///  A character on the line that is gathered.
    /// </summary>
    /// <param name="Place">Where it starts, of the parts that the line's length has.</param>
    /// <param name="Width">How many of them it takes.</param>
    /// <param name="Symbol">The character, in Unicode.</param>
    /// <param name="Styles">How it looks.</param>
    /// <param name="Face">The number of its font.</param>
    /// <param name="Blank">How wide a blank is beside a proportional character, or 0.</param>
    /// <param name="Ink">What it is printed in.</param>
    private readonly record struct LineText(
        int Place,
        int Width,
        char Symbol,
        PrintedStyles Styles,
        int Face,
        int Blank,
        PrinterInk Ink);
}
