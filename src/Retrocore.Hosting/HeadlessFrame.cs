// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  The picture that a machine run without a window ended with.
/// </summary>
/// <param name="Pixels">Its dots, four bytes each, a row after another.</param>
/// <param name="Width">How many dots across.</param>
/// <param name="Height">How many rows.</param>
/// <param name="IsOther">Whether the display is not the machine's first, such as the 128's 80 columns.</param>
/// <param name="ScanLines">How many of the display's lines the rows are, or 0 when it doesn't say.</param>
/// <param name="IsFiftyHertz">Whether the display has 50 pictures a second, as one for PAL does.</param>
internal sealed record HeadlessFrame(byte[] Pixels, int Width, int Height, bool IsOther, int ScanLines, bool IsFiftyHertz)
{
    /// <summary>
    ///  Gets the picture as a PNG file, a pixel for each dot.
    /// </summary>
    /// <returns>The file.</returns>
    internal byte[] ToPng() => PngImage.WriteColors(Pixels, Width, Height);
}
