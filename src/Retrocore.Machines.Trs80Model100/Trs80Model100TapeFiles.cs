// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  Makes a tape of Model 100 files, as the ROM's <c>CSAVE</c>, <c>CSAVEM</c> and <c>SAVE "CAS:"</c> write them, and
///  reads the files from a tape.
/// </summary>
/// <remarks>
///  <para>
///   Each block, as the ROM writes it (<c>Files.asm</c> and <c>Devices.asm</c>), starts with the motor's wait, about
///   two thirds of a second to reach speed, then a leader of 512 bytes of <c>$55</c> and the sync byte <c>$7F</c>, each
///   eight cycles with the most significant bit first (<c>CASBYT</c>). Its bytes follow, each a start cycle of a 0 and
///   then eight bits (<c>DATAW</c>), and it ends with its checksum, the negated sum of its bytes, and 20 zeros
///   (<c>CASEND</c>). A 1 is a cycle of 2400 Hz and a 0 one of 1200 Hz; each byte's first half cycle is longer by the
///   ROM's work between bytes, as a recording of its <c>CSAVE</c> times them.
///  </para>
///  <para>
///   A file is a header block, its kind (<c>$D3</c> for <c>.BA</c>, <c>$9C</c> for <c>.DO</c>, <c>$D0</c> for
///   <c>.CO</c>), its name in six characters and ten bytes, the checksum leaving out the kind; then its data. A
///   <c>.BA</c> file's data is one block of <c>$8D</c> and its lines, without the zero link, whose length the header's
///   third and fourth bytes give; a <c>.CO</c> file's is one block of <c>$8D</c> and its bytes, its header's first six
///   bytes its load address, length and entry; a <c>.DO</c> file's is blocks of <c>$8D</c> and 256 bytes of its text,
///   the last padded with <c>$1A</c>, the checksums leaving out the <c>$8D</c>. A text of a whole number of blocks gets
///   a block of <c>$1A</c> after it, so a reader finds its end, which the ROM's own <c>CLOSE</c> leaves out; reading
///   one the ROM saved, the text ends where the next block is not its own, or is further than a block's gap. The
///   header's bytes the ROM takes from memory and does not use are written as zeros.
///  </para>
/// </remarks>
public static partial class Trs80Model100TapeFiles
{
    private const byte BasicKind = 0xD3;
    private const byte TextKind = 0x9C;
    private const byte MachineKind = 0xD0;
    private const byte DataMark = 0x8D;
    private const byte Leader = 0x55;
    private const byte Sync = 0x7F;
    private const byte EndOfText = 0x1A;
    private const int LeaderBytes = 512;
    private const int TrailingZeros = 20;
    private const int NameLength = 6;
    private const int HeaderFields = 10;
    private const int TextBlock = 256;

    // A data byte's bits, its start bit and eight, and a leader byte's eight.
    private const int DataByteBits = 9;
    private const int LeaderByteBits = 8;


    // Half cycles in the 80C85's cycles: a 1's and a 0's, a leader byte's and a data byte's first half, which the ROM's
    // work between bytes stretches, and the motor's wait to reach speed before a block, as a recording of CSAVE has
    // them.
    private const int OneHalf = 514;
    private const int ZeroHalf = 1028;
    private const int LeaderFirstHalf = 1329;
    private const int DataFirstHalf = 1392;
    private const int MotorWait = 1_573_958;

    /// <summary>
    ///  The most bits from a block's checksum to the next block's sync: its 20 zeros, the leader and the sync, and the
    ///  motor's wait, which a recording's noise may make as many bits as it holds cycles of 2400 Hz. A text's next
    ///  block is no further, or it is not the text's own but a later file's, whose header was lost.
    /// </summary>
    internal const int NextBlockBits =
        (TrailingZeros * DataByteBits) + ((LeaderBytes + 1) * LeaderByteBits) + (MotorWait / (2 * OneHalf)) + 1;

    // A half cycle shorter than a 1800 Hz cycle's is a 1's.
    private const int Threshold = Trs80Model100Timing.ClockHertz / 1800 / 2;

    /// <summary>
    ///  Makes a tape of files, one after another.
    /// </summary>
    /// <param name="files">The files.</param>
    /// <returns>The tape, starting low with the motor's wait.</returns>
    /// <exception cref="ArgumentException">
    ///  A file's name or kind is not a Model 100 file's, or its bytes are not as RAM holds such a file.
    /// </exception>
    public static Trs80Model100Tape ToTape(IEnumerable<Trs80Model100TapeFile> files) => ToTape(files, endWholeText: true);

    /// <summary>
    ///  Makes a tape of files, with or without the block of <c>$1A</c> after a text of whole blocks, which the ROM's
    ///  <c>CLOSE</c> leaves out.
    /// </summary>
    /// <param name="files">The files.</param>
    /// <param name="endWholeText">Whether a text of whole blocks gets a block of <c>$1A</c> after it.</param>
    /// <returns>The tape.</returns>
    internal static Trs80Model100Tape ToTape(IEnumerable<Trs80Model100TapeFile> files, bool endWholeText)
    {
        ArgumentNullException.ThrowIfNull(files);
        List<int> halves = [];
        foreach (Trs80Model100TapeFile file in files) { Write(halves, file, endWholeText); }
        return new Trs80Model100Tape(startsHigh: false, halves);
    }

    /// <summary>
    ///  Reads the files from a tape: each header whose checksum holds, with the data after it.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>
    ///  The files, in the tape's order; a file whose data is cut short or fails its checksum is left out.
    /// </returns>
    public static IReadOnlyList<Trs80Model100TapeFile> FromTape(Trs80Model100Tape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        BitReader reader = new(Bits(tape.HalfCycles));
        List<Trs80Model100TapeFile> files = [];
        while (reader.NextBlock())
        {
            // A block that is not a good header, garbled or a data block, is passed over for the next.
            if (reader.Bytes(1 + NameLength + HeaderFields + 1) is not { } header
                || header[0] is not (BasicKind or TextKind or MachineKind)
                || !Sums(header.AsSpan(1)))
            {
                continue;
            }

            string name = Encoding.ASCII.GetString(header, 1, NameLength).TrimEnd(' ');
            ReadOnlySpan<byte> fields = header.AsSpan(1 + NameLength, HeaderFields);
            int resume = reader.Position;
            Trs80Model100TapeFile? file = header[0] switch
            {
                BasicKind => ReadBasic(reader, name, fields),
                MachineKind => ReadMachine(reader, name, fields),
                _ => ReadText(reader, name)
            };

            if (file is null)
            {
                // Its data is not there: the next header may be.
                reader.Position = resume;
                continue;
            }

            files.Add(file);
        }

        return files;
    }

    private static Trs80Model100TapeFile? ReadBasic(BitReader reader, string name, ReadOnlySpan<byte> fields)
    {
        int length = fields[2] | (fields[3] << 8);
        if (Data(reader, length) is not { } lines) { return null; }
        return new(name, "BA", [.. lines, 0, 0]);
    }

    private static Trs80Model100TapeFile? ReadMachine(BitReader reader, string name, ReadOnlySpan<byte> fields)
    {
        int length = fields[2] | (fields[3] << 8);
        if (Data(reader, length) is not { } bytes) { return null; }
        return new(name, "CO", [.. fields[..6], .. bytes]);
    }

    // A text's blocks, to the first $1A; the ROM's CLOSE writes no block of $1A after a text of whole blocks, so one
    // ends too where the next block is not one of its data blocks, is further than a block's gap (NextBlockBits), or
    // the tape ends.
    private static Trs80Model100TapeFile? ReadText(BitReader reader, string name)
    {
        List<byte> text = [];
        int blocks = 0;
        while (true)
        {
            int before = reader.Position;
            if (Data(reader, TextBlock, within: NextBlockBits) is not { } block)
            {
                reader.Position = before;
                return blocks == 0 ? null : new(name, "DO", [.. text, EndOfText]);
            }

            blocks++;
            int end = Array.IndexOf(block, EndOfText);
            if (end >= 0)
            {
                text.AddRange(block.AsSpan(0, end));
                return new(name, "DO", [.. text, EndOfText]);
            }

            text.AddRange(block);
        }
    }

    // A data block's bytes: the next block, its sync within so many bits of here, its mark, the bytes, and a checksum
    // that holds.
    private static byte[]? Data(BitReader reader, int length, int within = int.MaxValue)
    {
        int from = reader.Position;
        if (!reader.NextBlock() || reader.Position - from > within || reader.Bytes(1 + length + 1) is not { } block)
        {
            return null;
        }

        if (block[0] != DataMark || !Sums(block.AsSpan(1))) { return null; }
        return block[1..^1];
    }

    // Whether bytes and the checksum after them add to 0.
    private static bool Sums(ReadOnlySpan<byte> bytes)
    {
        byte sum = 0;
        foreach (byte value in bytes) { sum += value; }
        return sum == 0;
    }

    private static void Write(List<int> halves, Trs80Model100TapeFile file, bool endWholeText)
    {
        ArgumentNullException.ThrowIfNull(file);
        string name = CheckName(file.Name);
        byte[] bytes = file.Bytes;
        byte[] fields = new byte[HeaderFields];
        switch (file.Extension.ToUpperInvariant())
        {
            case "BA":
            {
                if (BasicLength(bytes) is not int length)
                {
                    throw new ArgumentException($"{file.Name}.BA's lines do not end with the zero link.", nameof(file));
                }

                if (length is 0 or > ushort.MaxValue)
                {
                    throw new ArgumentException(
                        $"{file.Name}.BA has {length} bytes of lines; a tape's file has 1 to 65535.",
                        nameof(file));
                }

                fields[2] = (byte)length;
                fields[3] = (byte)(length >> 8);
                Header(halves, BasicKind, name, fields);
                Block(halves, bytes.AsSpan(0, length));
                break;
            }

            case "CO":
            {
                if (bytes.Length < 6 || (bytes[2] | (bytes[3] << 8)) != bytes.Length - 6)
                {
                    throw new ArgumentException($"{file.Name}.CO's header does not give its length.", nameof(file));
                }

                bytes.AsSpan(0, 6).CopyTo(fields);
                Header(halves, MachineKind, name, fields);
                Block(halves, bytes.AsSpan(6));
                break;
            }

            case "DO":
            {
                int end = Array.IndexOf(bytes, EndOfText);
                ReadOnlySpan<byte> text = end < 0 ? bytes : bytes.AsSpan(0, end);
                Header(halves, TextKind, name, fields);
                for (int at = 0; ; at += TextBlock)
                {
                    byte[] block = new byte[TextBlock];
                    block.AsSpan().Fill(EndOfText);
                    int count = Math.Min(TextBlock, text.Length - at);
                    text.Slice(at, count).CopyTo(block);
                    if (count == 0 && at != 0 && !endWholeText) { break; }
                    Block(halves, block);
                    if (count < TextBlock) { break; }
                }

                break;
            }

            default:
                throw new ArgumentException($"{file.Extension} is not a Model 100 file's kind: BA, DO or CO.", nameof(file));
        }
    }

    /// <summary>
    ///  Checks a name for a tape's file: one to six printable characters, without spaces or dots, in capitals. The
    ///  ROM's NAMFIL refuses only control characters and the dot; this leaves out spaces too, which a name read back
    ///  loses.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name in capitals, without trailing spaces.</returns>
    /// <exception cref="ArgumentException">The name is not a tape file's.</exception>
    public static string CheckName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string upper = name.TrimEnd(' ').ToUpperInvariant();
        if (upper.Length is 0 or > NameLength || upper.Any(c => c is <= ' ' or > '~' or '.'))
        {
            throw new ArgumentException(
                $"\"{name}\" is not a name for a Model 100 tape's file: one to six printable characters, without spaces or dots.",
                nameof(name));
        }

        return upper;
    }

    // A .BA file's lines' length, to its zero link: each line is a link, a line number and tokens ended by a zero.
    private static int? BasicLength(ReadOnlySpan<byte> bytes)
    {
        int at = 0;
        while (at + 1 < bytes.Length)
        {
            if (bytes[at] == 0 && bytes[at + 1] == 0) { return at; }
            if (at + 4 > bytes.Length) { return null; }
            int end = bytes[(at + 4)..].IndexOf((byte)0);
            if (end < 0) { return null; }
            at += 4 + end + 1;
        }

        return null;
    }

    /// <summary>
    ///  Makes a tape file's name from a host file's: the first six of its printable characters that are not spaces or
    ///  dots, in capitals.
    /// </summary>
    /// <param name="stem">The host file's name, without its extension.</param>
    /// <returns>The name.</returns>
    /// <exception cref="ArgumentException">The name has none of those characters.</exception>
    public static string NameFrom(string stem)
    {
        ArgumentNullException.ThrowIfNull(stem);
        string kept = new([.. stem.Where(c => c is > ' ' and <= '~' and not '.').Take(NameLength)]);
        return kept.Length == 0
            ? throw new ArgumentException($"\"{stem}\" has no characters for a tape's file's name.", nameof(stem))
            : kept.ToUpperInvariant();
    }

    // A header block: the leader, the kind, the name in six characters and the fields, with a checksum leaving out the
    // kind.
    private static void Header(List<int> halves, byte kind, string name, ReadOnlySpan<byte> fields)
    {
        byte[] bytes = new byte[NameLength + HeaderFields];
        Encoding.ASCII.GetBytes(name.PadRight(NameLength)).CopyTo(bytes, 0);
        fields.CopyTo(bytes.AsSpan(NameLength));
        LeaderAndSync(halves);
        DataByte(halves, kind);
        Checked(halves, bytes);
    }

    // A data block: the leader, the mark, and the bytes with a checksum leaving out the mark.
    private static void Block(List<int> halves, ReadOnlySpan<byte> bytes)
    {
        LeaderAndSync(halves);
        DataByte(halves, DataMark);
        Checked(halves, bytes);
    }

    // Bytes, their checksum and the 20 zeros after it.
    private static void Checked(List<int> halves, ReadOnlySpan<byte> bytes)
    {
        byte sum = 0;
        foreach (byte value in bytes)
        {
            DataByte(halves, value);
            sum += value;
        }

        DataByte(halves, (byte)-sum);
        for (int zero = 0; zero < TrailingZeros; zero++) { DataByte(halves, 0); }
    }

    // The motor's wait, merged into the first half of the leader's first cycle, the leader and the sync byte.
    private static void LeaderAndSync(List<int> halves)
    {
        int first = halves.Count;
        for (int count = 0; count < LeaderBytes; count++) { Bits(halves, Leader, LeaderFirstHalf); }
        Bits(halves, Sync, LeaderFirstHalf);
        halves[first] = MotorWait;
    }

    // A byte with its start cycle, a 0 whose first half is stretched.
    private static void DataByte(List<int> halves, byte value)
    {
        halves.Add(DataFirstHalf);
        halves.Add(ZeroHalf);
        Bits(halves, value, firstHalf: 0);
    }

    // Eight bits, the most significant first; a first half, if not 0, stretches the first cycle's first half.
    private static void Bits(List<int> halves, byte value, int firstHalf)
    {
        for (int bit = 7; bit >= 0; bit--)
        {
            int half = (value & (1 << bit)) != 0 ? OneHalf : ZeroHalf;
            halves.Add(bit == 7 && firstHalf != 0 ? firstHalf : half);
            halves.Add(half);
        }
    }

    // The tape's bits: two half cycles alike are a cycle, short a 1 and long a 0; a half that does not pair with the
    // next is passed over, so the reading finds its way back to the cycles.
    private static List<bool> Bits(IReadOnlyList<int> halves)
    {
        List<bool> bits = [];
        int index = 0;
        while (index + 1 < halves.Count)
        {
            bool shortFirst = halves[index] < Threshold;
            if (shortFirst != halves[index + 1] < Threshold)
            {
                index++;
                continue;
            }

            bits.Add(shortFirst);
            index += 2;
        }

        return bits;
    }
}
