// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A picture that a program sent as dots.
/// </summary>
/// <param name="Column">Its left edge, in the paper's columns.</param>
/// <param name="Row">Its top edge, in the paper's rows.</param>
/// <param name="Width">Its width, in columns.</param>
/// <param name="Height">Its height, in rows.</param>
/// <param name="Image">It as a PNG file.</param>
internal sealed record PrintedPicture(int Column, int Row, int Width, int Height, byte[] Image)
{
    /// <summary>
    ///  Gets the row below it.
    /// </summary>
    public int Bottom => Row + Height;
}
