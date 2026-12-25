// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  Tells what is on an MSX's <c>.cas</c> tape by its first block.
/// </summary>
public static class MsxTapeFiles
{
    // The first block is one of these ten times, then the file's name.
    private const int Repeats = 10;

    /// <summary>
    ///  Gets whether a <c>.cas</c> file is an MSX's, which starts with the marker that stands for a block's leader.
    /// </summary>
    /// <param name="tape">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsTape(ReadOnlySpan<byte> tape) => tape.StartsWith(MsxTapeSignal.Marker);

    /// <summary>
    ///  Gets what kind of file a tape starts with.
    /// </summary>
    /// <param name="tape">The <c>.cas</c> file's bytes.</param>
    /// <returns>The kind, or <see langword="null"/> when it isn't one of BASIC's.</returns>
    public static MsxTapeFile? First(ReadOnlySpan<byte> tape)
    {
        if (!IsTape(tape) || tape.Length < MsxTapeSignal.Marker.Length + Repeats) { return null; }
        ReadOnlySpan<byte> block = tape.Slice(MsxTapeSignal.Marker.Length, Repeats);
        return block.ContainsAnyExcept(block[0])
            ? null
            : block[0] switch
            {
                0xD3 => MsxTapeFile.Basic,
                0xEA => MsxTapeFile.Text,
                0xD0 => MsxTapeFile.Memory,
                _ => null
            };
    }
}
