// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  One of the <see cref="ImageWriter"/>'s pitches.
/// </summary>
/// <param name="DotsPerLine">How many columns of dots its 8-inch line has.</param>
/// <param name="IsProportional">Whether its characters have widths of their own; others are 8 dots wide.</param>
internal readonly record struct ImageWriterPitch(int DotsPerLine, bool IsProportional = false)
{
    /// <summary>
    ///  Gets 12 characters to the inch, the pitch the printer starts with.
    /// </summary>
    internal static ImageWriterPitch Elite { get; } = new(768);

    /// <summary>
    ///  Gets the pitch that a code after <c>ESC</c> selects.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns>The pitch, or null when the code isn't a pitch's.</returns>
    internal static ImageWriterPitch? FromCode(byte code) => (char)code switch
    {
        'n' => new(576),
        'N' => new(640),
        'E' => Elite,
        'e' => new(856),
        'q' => new(960),
        'Q' => new(1088),
        'p' => new(1152, IsProportional: true),
        'P' => new(1280, IsProportional: true),
        _ => null
    };
}
