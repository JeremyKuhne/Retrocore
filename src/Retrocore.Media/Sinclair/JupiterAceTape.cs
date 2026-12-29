// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  The files on a Jupiter Ace's tape, which <c>SAVE</c> and <c>BSAVE</c> write as a Spectrum's ROM does its blocks.
/// </summary>
/// <remarks>
///  <para>
///   A file is two blocks. The first is the header of 25 bytes: 0 for words of the dictionary and anything else for
///   bytes of memory, the name in ten characters, the length of the data, its address and what else the ROM needs to
///   join the words to the dictionary (the Jupiter Ace Resource Site's <i>Tape format</i>; the ROM at <c>$1A14</c>).
///   <see cref="SpectrumTape.FromAceTap"/> has the <c>.tap</c> image of it.
///  </para>
/// </remarks>
public static class JupiterAceTape
{
    /// <summary>
    ///  The bytes of a header.
    /// </summary>
    public const int HeaderSize = 25;

    private const int NameLength = 10;

    /// <summary>
    ///  Gets the files on a tape.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>Each file's name and whether it is words of the dictionary, not bytes of memory.</returns>
    public static IReadOnlyList<(string Name, bool IsDictionary)> Files(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        List<(string, bool)> files = [];
        foreach (ReadOnlyMemory<byte> block in tape.Blocks)
        {
            // The kind, 0, the header and the checksum.
            ReadOnlySpan<byte> data = SpectrumTape.StandardData(block.Span);
            if (data.Length != HeaderSize + 2 || data[0] != 0) { continue; }
            files.Add((Encoding.Latin1.GetString(data.Slice(2, NameLength)).TrimEnd(), data[1] == 0));
        }

        return files;
    }

    /// <summary>
    ///  Gets the files in a tape's image, <c>.tap</c> or <c>.tzx</c>.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>Each file's name and kind, as on a tape; none for an image that isn't a Jupiter Ace's.</returns>
    public static IReadOnlyList<(string Name, bool IsDictionary)> Files(ReadOnlySpan<byte> image)
    {
        try
        {
            return Files(SpectrumTapeCodec.LoadAce(image).Tape);
        }
        catch (InvalidDataException)
        {
            return [];
        }
    }
}
