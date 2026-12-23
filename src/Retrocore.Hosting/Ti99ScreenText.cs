// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  Reads the text on a TI-99/4A's screen: the characters the VDP's name table shows, known by their patterns.
/// </summary>
/// <remarks>
///  <para>
///   The VDP has no character set of its own: a program loads the patterns, under any codes, so TI BASIC shows its
///   characters <c>&gt;60</c> above their ASCII codes. A name is the character whose pattern in the console's GROM 0
///   it shows: its two sets, the title screen's capitals at <c>G&gt;04B4</c>, 8 bytes each from the space on, and the
///   rest's at <c>G&gt;06B4</c>, 7 bytes each under a blank row (<c>&gt;23</c> lower in the 99/4QI's). The 99/4's are at
///   <c>G&gt;0466</c> and <c>G&gt;0666</c>, the second 6 bytes each between two blank rows, up to <c>_</c>. A pattern that
///   is in neither, such as a program's own, is the character its code is in ASCII, or a space for a code that isn't a
///   printable character's.
///  </para>
/// </remarks>
internal sealed class Ti99ScreenText
{
    private const int NameCount = 256;

    private readonly Dictionary<ulong, char> _characters = [];

    /// <summary>
    ///  Creates the reader for a console.
    /// </summary>
    /// <param name="grom0">The contents of the console's GROM 0.</param>
    /// <param name="model">The console.</param>
    internal Ti99ScreenText(ReadOnlySpan<byte> grom0, Ti99Model model = Ti99Model.Ti994A)
    {
        // Where the sets are, the second's bytes for a character, and its last character.
        (int capitals, int set, int size, char last) = model switch
        {
            Ti99Model.Ti994QI => (0x0491, 0x0691, 7, '~'),
            Ti99Model.Ti994 => (0x0466, 0x0666, 6, '_'),
            _ => (0x04B4, 0x06B4, 7, '~')
        };

        _characters.Add(0, ' ');
        Span<byte> pattern = stackalloc byte[8];
        for (int code = ' '; code <= last; code++)
        {
            pattern.Clear();
            grom0.Slice(set + ((code - ' ') * size), size).CopyTo(pattern[1..]);
            _characters.TryAdd(BinaryPrimitives.ReadUInt64BigEndian(pattern), (char)code);
        }

        for (int code = ' '; code <= '_'; code++)
        {
            ulong capital = BinaryPrimitives.ReadUInt64BigEndian(grom0[(capitals + ((code - ' ') * 8))..]);
            _characters.TryAdd(capital, (char)code);
        }
    }

    /// <summary>
    ///  Reads the screen's rows, whether or not the screen is on.
    /// </summary>
    /// <param name="video">The VDP.</param>
    /// <returns>The 24 rows, 32 characters wide, or 40 in text mode; null in the bitmap and multicolor modes.</returns>
    internal string[]? Rows(Tms9918 video)
    {
        ReadOnlySpan<byte> registers = video.Registers;
        bool bitmap = video.Model != Tms9918Model.Tms9918 && (registers[0] & 0x02) != 0;
        bool multicolor = (registers[1] & 0x08) != 0;
        if (bitmap || multicolor) { return null; }

        ReadOnlySpan<byte> memory = video.Memory;
        ReadOnlySpan<byte> patterns = memory.Slice((registers[4] & 0x07) << 11, NameCount * 8);
        Span<char> characters = stackalloc char[NameCount];
        for (int name = 0; name < NameCount; name++)
        {
            ulong pattern = BinaryPrimitives.ReadUInt64BigEndian(patterns[(name * 8)..]);
            characters[name] = _characters.TryGetValue(pattern, out char character)
                ? character
                : name is >= ' ' and <= '~' ? (char)name : ' ';
        }

        int columns = (registers[1] & 0x10) != 0 ? 40 : 32;
        int names = (registers[2] & 0x0F) << 10;
        string[] rows = new string[24];
        Span<char> line = stackalloc char[columns];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < columns; column++)
            {
                line[column] = characters[memory[names + (row * columns) + column]];
            }

            rows[row] = new string(line);
        }

        return rows;
    }
}
