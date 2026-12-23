// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  A GEMDOS program file, a <c>.PRG</c>, <c>.APP</c>, <c>.TOS</c> or <c>.TTP</c>: the lengths of its segments and its
///  symbols.
/// </summary>
/// <remarks>
///  <para>
///   The file is as Atari's <em>GEMDOS Reference Manual</em>, "Executable Files", describes it: a header that starts
///   with <c>$601A</c>, the text and data segments, the symbol table and the fixups. A symbol is 14 bytes: eight for
///   its name, a word for its type and a long word for its value.
///  </para>
///  <para>
///   The manual doesn't say what a value counts from. HiSoft's GenST 2.08 counts from the start of the symbol's own
///   segment; other linkers count from the start of the text. A value past the end of its segment tells the second
///   kind, and a table with none is taken to be of the first. GenST's extended symbols, from its <c>OPT X+</c>, have
///   <c>$48</c> in the type's low byte and up to 14 more characters of the name in the next entry. Both were read from
///   programs it assembled in the emulated machine.
///  </para>
/// </remarks>
internal sealed class StProgram
{
    /// <summary>
    ///  The word a program starts with.
    /// </summary>
    internal const int Signature = 0x601A;

    /// <summary>
    ///  The length of the header, which the text follows.
    /// </summary>
    internal const int HeaderLength = 0x1C;

    private const int SymbolLength = 14;
    private const int ShortName = 8;
    private const int TypeOffset = 8;
    private const int ValueOffset = 10;
    private const int Extended = 0x48;
    private const int Equated = 0x4000;
    private const int InData = 0x0400;
    private const int InText = 0x0200;
    private const int InBss = 0x0100;

    /// <summary>
    ///  Reads a program.
    /// </summary>
    /// <param name="bytes">The file.</param>
    /// <exception cref="InvalidDataException">The file isn't a program or is cut short.</exception>
    internal StProgram(byte[] bytes)
    {
        if (!IsProgram(bytes)) { throw new InvalidDataException("A GEMDOS program starts with $601A."); }
        Bytes = bytes;
        TextLength = Long(bytes, 0x02);
        DataLength = Long(bytes, 0x06);
        BssLength = Long(bytes, 0x0A);
        uint symbols = Long(bytes, 0x0E);
        ulong end = (ulong)HeaderLength + TextLength + DataLength + symbols;
        if (end > (ulong)bytes.Length)
        {
            throw new InvalidDataException(
                $"The program's header gives it {end} bytes, and the file has {bytes.Length}.");
        }

        ReadOnlySpan<byte> table = bytes.AsSpan((int)(end - symbols), (int)symbols);

        // A compiler that writes another kind of table says so in the header's reserved word.
        bool known = Long(bytes, 0x12) == 0 && symbols % SymbolLength == 0;
        Symbols = known ? ReadSymbols(table) : [];
        HasOtherSymbols = !known && symbols != 0;
    }

    /// <summary>
    ///  Gets the file.
    /// </summary>
    internal byte[] Bytes { get; }

    /// <summary>
    ///  Gets the length of the text segment, the program's code.
    /// </summary>
    internal uint TextLength { get; }

    /// <summary>
    ///  Gets the length of the data segment, which follows the text in memory.
    /// </summary>
    internal uint DataLength { get; }

    /// <summary>
    ///  Gets the length of the BSS, the memory after the data that starts as zeros.
    /// </summary>
    internal uint BssLength { get; }

    /// <summary>
    ///  Gets the program's symbols, in the file's order.
    /// </summary>
    internal IReadOnlyList<StProgramSymbol> Symbols { get; }

    /// <summary>
    ///  Gets whether the file has a symbol table of a kind that isn't read.
    /// </summary>
    internal bool HasOtherSymbols { get; }

    /// <summary>
    ///  Gets whether a file starts as a program does.
    /// </summary>
    /// <param name="bytes">The file.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsProgram(ReadOnlySpan<byte> bytes) =>
        bytes.Length >= HeaderLength && BinaryPrimitives.ReadUInt16BigEndian(bytes) == Signature;

    private List<StProgramSymbol> ReadSymbols(ReadOnlySpan<byte> table)
    {
        List<(string Name, int Type, uint Value)> entries = [];
        for (int offset = 0; offset < table.Length; offset += SymbolLength)
        {
            ReadOnlySpan<byte> entry = table.Slice(offset, SymbolLength);
            int type = BinaryPrimitives.ReadUInt16BigEndian(entry[TypeOffset..]);
            string name = Text(entry[..ShortName]);
            if ((type & 0xFF) == Extended && offset + (2 * SymbolLength) <= table.Length)
            {
                offset += SymbolLength;
                name += Text(table.Slice(offset, SymbolLength));
            }

            entries.Add((name, type, BinaryPrimitives.ReadUInt32BigEndian(entry[ValueOffset..])));
        }

        // One value that can't be in its segment makes them all count from the text's start.
        bool fromText = entries.Any(entry => entry.Value > SegmentOf(entry.Type).Length);
        List<StProgramSymbol> symbols = [];
        foreach ((string name, int type, uint value) in entries)
        {
            bool constant = (type & Equated) != 0 && (type & (InText | InData | InBss)) == 0;
            bool placed = (type & (InText | InData | InBss)) != 0;
            if (name.Length == 0 || !(constant || placed)) { continue; }
            symbols.Add(new(name, constant || fromText ? value : value + SegmentOf(type).Start, constant));
        }

        return symbols;
    }

    // The segment a symbol's type puts it in, or all there is for one in none.
    private (uint Start, uint Length) SegmentOf(int type) => (type & (InText | InData | InBss)) switch
    {
        InText => (0, TextLength),
        InData => (TextLength, DataLength),
        InBss => (TextLength + DataLength, BssLength),
        _ => (0, uint.MaxValue)
    };

    private static string Text(ReadOnlySpan<byte> bytes)
    {
        int end = bytes.IndexOf((byte)0);
        return Encoding.Latin1.GetString(end < 0 ? bytes : bytes[..end]).TrimEnd();
    }

    private static uint Long(ReadOnlySpan<byte> bytes, int offset) =>
        BinaryPrimitives.ReadUInt32BigEndian(bytes[offset..]);
}
