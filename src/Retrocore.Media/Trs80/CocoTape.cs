// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A Color Computer cassette file: a machine-language file, the kind Color BASIC's <c>CLOADM</c> loads and
///  <c>EXEC</c> starts, or a BASIC program, which <c>CLOAD</c> loads; as the bytes of a <c>.cas</c> image, which a
///  tape of several files holds one after another.
/// </summary>
/// <remarks>
///  <para>
///   Each block is <c>$55</c>, the <c>$3C</c> sync byte, its type (0 the name file, 1 data, <c>$FF</c> the end of the
///   file), its length, its data, a checksum and <c>$55</c> again; the checksum is the sum of the type, the length and
///   the data, modulo 256 (<c>SNDBLK</c> and <c>GETBLK</c> in ColorBasic.asm). The tape is a leader of 128 <c>$55</c>
///   bytes and the name file block, then another leader and the data in blocks of 255, then the end block. The name
///   file's 15 bytes are the name, padded to eight with spaces; the file type, 2 for machine language; the ASCII flag,
///   0; the gap flag, 0, for a file written without gaps, whose data blocks <c>CLOADM</c> stores where the file loads;
///   the address <c>EXEC</c> starts and the address the file loads at, each high byte first. <c>CLOADM</c> stores the
///   data blocks one after another from the load address.
///  </para>
///  <para>
///   A BASIC program's name file has type 0, its flags 0, as <c>CSAVE</c> writes it, crunched and without gaps, and
///   no addresses, which <c>CSAVE</c> leaves as they were and <c>CLOAD</c> does not read; its data blocks hold the
///   program's bytes as they were in memory, from its first line's link to the zero link after its last.
///   <c>CLOAD</c> stores them from the start of BASIC's program, <c>TXTTAB</c>, and links the lines again for where
///   they are.
///  </para>
/// </remarks>
public static class CocoTape
{
    /// <summary>
    ///  The most characters a file's name has.
    /// </summary>
    public const int NameLength = 8;

    /// <summary>
    ///  The most bytes a data block holds.
    /// </summary>
    public const int BlockSize = 255;

    /// <summary>
    ///  The file type of a machine-language file, which <c>CLOADM</c> loads.
    /// </summary>
    public const byte MachineLanguage = 2;

    /// <summary>
    ///  The file type of a BASIC program, which <c>CLOAD</c> loads.
    /// </summary>
    public const byte Basic = 0;

    /// <summary>
    ///  The file type of a data file.
    /// </summary>
    internal const byte Data = 1;

    /// <summary>
    ///  The leader's byte.
    /// </summary>
    internal const byte Leader = 0x55;

    /// <summary>
    ///  The byte before a block's type.
    /// </summary>
    internal const byte Sync = 0x3C;

    /// <summary>
    ///  The type of a name block.
    /// </summary>
    internal const byte NameBlock = 0x00;

    /// <summary>
    ///  The type of a data block.
    /// </summary>
    internal const byte DataBlock = 0x01;

    /// <summary>
    ///  The type of the block that ends a file.
    /// </summary>
    internal const byte EndBlock = 0xFF;

    // The leader's $55 bytes, as CSAVEM writes them.
    private const int LeaderLength = 128;

    /// <summary>
    ///  Writes a tape of a machine-language file.
    /// </summary>
    /// <param name="name">
    ///  The file's name: 1 to 8 capital letters and digits from a letter, which CLOADM's quotes take.
    /// </param>
    /// <param name="address">Where the bytes load.</param>
    /// <param name="bytes">The bytes, at least one, ending at or below <c>$FFFF</c>.</param>
    /// <param name="entry">Where <c>EXEC</c> starts the program.</param>
    /// <returns>The <c>.cas</c> image's bytes.</returns>
    /// <exception cref="ArgumentException">The name, the address or the bytes are not a tape's.</exception>
    public static byte[] Write(string name, int address, ReadOnlySpan<byte> bytes, int entry)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (!IsName(name))
        {
            throw new ArgumentException($"A cassette file's name is 1 to {NameLength} capital letters and digits from a letter; '{name}' is not.", nameof(name));
        }

        if (bytes.IsEmpty || address < 0 || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("A cassette file holds at least one byte, from an address the bytes fit after.", nameof(bytes));
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)entry, 0xFFFFu, nameof(entry));
        return WriteFile(name, MachineLanguage, entry, address, bytes);
    }

    /// <summary>
    ///  Writes a tape of a BASIC program, as <c>CSAVE</c> writes it.
    /// </summary>
    /// <param name="name">
    ///  The program's name: 1 to 8 capital letters and digits from a letter, which CLOAD's quotes take.
    /// </param>
    /// <param name="program">
    ///  The program's bytes as they are in memory, from its first line's link to the zero link after its last.
    /// </param>
    /// <returns>The <c>.cas</c> image's bytes.</returns>
    /// <exception cref="ArgumentException">The name or the program is not a tape's.</exception>
    public static byte[] WriteBasic(string name, ReadOnlySpan<byte> program)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (!IsName(name))
        {
            throw new ArgumentException($"A cassette file's name is 1 to {NameLength} capital letters and digits from a letter; '{name}' is not.", nameof(name));
        }

        if (program.Length < 2)
        {
            throw new ArgumentException("A BASIC program holds at least its zero link.", nameof(program));
        }

        return WriteFile(name, Basic, entry: 0, address: 0, program);
    }

    // A file: a leader and its name block, then another leader, its data in blocks of 255 and the end block.
    private static byte[] WriteFile(string name, byte type, int entry, int address, ReadOnlySpan<byte> bytes)
    {
        byte[] header =
        [
            .. name.PadRight(NameLength).Select(character => (byte)character),
            type, 0, 0,
            (byte)(entry >> 8), (byte)entry,
            (byte)(address >> 8), (byte)address
        ];

        return WriteFile(header, bytes, hasGaps: false);
    }

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="header">The name block's 15 bytes.</param>
    /// <param name="bytes">The data blocks' bytes.</param>
    /// <param name="hasGaps">
    ///  Whether every block has a leader, as <c>CSAVE</c> with <c>A</c> and <c>PRINT #-1</c> write a file, and the
    ///  header says so too.
    /// </param>
    /// <returns>The tape's bytes.</returns>
    internal static byte[] WriteFile(ReadOnlySpan<byte> header, ReadOnlySpan<byte> bytes, bool hasGaps)
    {
        List<byte> tape = [.. Enumerable.Repeat(Leader, LeaderLength)];
        Block(tape, NameBlock, header);
        if (!hasGaps) { tape.AddRange(Enumerable.Repeat(Leader, LeaderLength)); }
        for (int offset = 0; offset < bytes.Length; offset += BlockSize)
        {
            if (hasGaps) { tape.AddRange(Enumerable.Repeat(Leader, LeaderLength)); }
            Block(tape, DataBlock, bytes.Slice(offset, Math.Min(BlockSize, bytes.Length - offset)));
        }

        if (hasGaps) { tape.AddRange(Enumerable.Repeat(Leader, LeaderLength)); }
        Block(tape, EndBlock, []);
        return [.. tape];
    }

    /// <summary>
    ///  Writes a leader and a name block, up to its checksum.
    /// </summary>
    /// <param name="header">The block's 15 bytes.</param>
    /// <returns>The tape's bytes.</returns>
    internal static byte[] WriteHeader(ReadOnlySpan<byte> header)
    {
        List<byte> tape = [.. Enumerable.Repeat(Leader, LeaderLength)];
        Block(tape, NameBlock, header);
        return [.. tape[..^1]];
    }

    /// <summary>
    ///  Reads a tape of a machine-language file back, checking each block's checksum.
    /// </summary>
    /// <param name="tape">The <c>.cas</c> image's bytes.</param>
    /// <returns>The file's name, without its padding, its load address, its bytes and its entry address.</returns>
    /// <exception cref="InvalidDataException">
    ///  The tape is not one machine-language file, ends early, or a block's checksum is wrong.
    /// </exception>
    public static (string Name, int Address, byte[] Bytes, int Entry) Read(ReadOnlySpan<byte> tape)
    {
        int at = 0;
        (byte type, byte[] header) = NextBlock(tape, ref at);
        if (type != NameBlock || header.Length != 15 || header[8] != MachineLanguage)
        {
            throw new InvalidDataException("The tape does not start with a machine-language file's name block.");
        }

        string name = new([.. header[..NameLength].Select(value => (char)value)]);
        int entry = (header[11] << 8) | header[12];
        int address = (header[13] << 8) | header[14];
        List<byte> bytes = [];
        while (true)
        {
            (type, byte[] data) = NextBlock(tape, ref at);
            if (type == EndBlock) { return (name.TrimEnd(' '), address, [.. bytes], entry); }
            if (type != DataBlock)
            {
                throw new InvalidDataException($"A data block's type is 1 or $FF, not ${type:X2}.");
            }

            bytes.AddRange(data);
        }
    }

    /// <summary>
    ///  Reads every file on a tape, checking each block's checksum.
    /// </summary>
    /// <param name="tape">The <c>.cas</c> image's bytes.</param>
    /// <returns>
    ///  Each file's name, without its padding, its type, its data blocks' bytes, and the load and entry addresses its
    ///  name file gives, which mean nothing for a BASIC program: <c>CSAVE</c> leaves them as they were.
    /// </returns>
    /// <exception cref="InvalidDataException">A file ends early, or a block's checksum is wrong.</exception>
    public static IReadOnlyList<(string Name, byte Type, int Address, byte[] Bytes, int Entry)> ReadFiles(ReadOnlySpan<byte> tape)
    {
        List<(string Name, byte Type, int Address, byte[] Bytes, int Entry)> files = [];
        int at = 0;
        while (true)
        {
            int next = at;
            while (next < tape.Length && tape[next] != Sync) { next++; }
            if (next >= tape.Length) { return files; }
            (byte type, byte[] header) = NextBlock(tape, ref at);
            if (type != NameBlock || header.Length != 15)
            {
                throw new InvalidDataException("A file does not start with its name block.");
            }

            List<byte> bytes = [];
            while (true)
            {
                (type, byte[] data) = NextBlock(tape, ref at);
                if (type == EndBlock) { break; }
                if (type != DataBlock)
                {
                    throw new InvalidDataException($"A data block's type is 1 or $FF, not ${type:X2}.");
                }

                bytes.AddRange(data);
            }

            string name = new([.. header[..NameLength].Select(value => (char)value)]);
            files.Add((name.TrimEnd(' '), header[8], (header[13] << 8) | header[14], [.. bytes], (header[11] << 8) | header[12]));
        }
    }

    /// <summary>
    ///  Gets whether a name is a cassette file's: 1 to 8 capital letters and digits from a letter.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether CLOADM can take it.</returns>
    public static bool IsName(string name) =>
        name is { Length: > 0 and <= NameLength }
            && char.IsAsciiLetterUpper(name[0])
            && name.All(character => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character));

    private static void Block(List<byte> tape, byte type, ReadOnlySpan<byte> data)
    {
        int sum = type + data.Length;
        tape.Add(Leader);
        tape.Add(Sync);
        tape.Add(type);
        tape.Add((byte)data.Length);
        foreach (byte value in data)
        {
            tape.Add(value);
            sum += value;
        }

        tape.Add((byte)sum);
        tape.Add(Leader);
    }

    // The next block from the sync byte on: its type and data, its checksum checked.
    private static (byte Type, byte[] Data) NextBlock(ReadOnlySpan<byte> tape, ref int at)
    {
        while (at < tape.Length && tape[at] != Sync) { at++; }
        if (at + 3 > tape.Length) { throw new InvalidDataException("The tape ends before a block."); }
        byte type = tape[at + 1];
        int length = tape[at + 2];
        at += 3;
        if (at + length + 1 > tape.Length) { throw new InvalidDataException("The tape ends inside a block."); }
        byte[] data = tape.Slice(at, length).ToArray();
        int sum = type + length;
        foreach (byte value in data) { sum += value; }
        if (tape[at + length] != (byte)sum)
        {
            throw new InvalidDataException($"A block of type ${type:X2} has a bad checksum.");
        }

        at += length + 1;
        return (type, data);
    }
}
