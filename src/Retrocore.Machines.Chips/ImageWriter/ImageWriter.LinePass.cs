// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    /// <summary>
    ///  What the head prints of a line at once.
    /// </summary>
    /// <param name="Step">How many of the paper's steps below the line the head's wires are.</param>
    /// <param name="Ink">The inks that it prints in, each of which takes a pass of its own.</param>
    /// <param name="IsPicture">Whether it is a picture's dots.</param>
    private readonly record struct LinePass(int Step, PrinterInk Ink, bool IsPicture = false);
}
