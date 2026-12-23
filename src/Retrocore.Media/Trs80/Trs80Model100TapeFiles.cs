// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Trs80;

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
///   one the ROM saved, the text ends where no data block follows within half as long again as a block's gap
///   (<see cref="NextBlockCycles"/>). The header's bytes the ROM takes from memory and does not use are written as
///   zeros, and a <c>.CO</c> file's bytes past its header's length are left out.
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


    // Half cycles in the 80C85's cycles: a 1's and a 0's, a leader byte's and a data byte's first half, which the ROM's
    // work between bytes stretches, and the motor's wait to reach speed before a block, as a recording of CSAVE has
    // them.
    private const int OneHalf = 514;
    private const int ZeroHalf = 1028;
    private const int LeaderFirstHalf = 1329;
    private const int DataFirstHalf = 1392;
    private const int MotorWait = 1_573_958;

    /// <summary>
    ///  Gets the CPU cycles of a block's gap as the ROM writes it, from the checksum before it to its sync's end: the 20
    ///  zeros, the motor's wait and the leader and sync.
    /// </summary>
    internal static long GapCycles { get; } = Gap();

    /// <summary>
    ///  Gets the most CPU cycles from a block's checksum to the next data block's sync for the next to be the same
    ///  file's: half as long again as the ROM's gap. A later file's data block, whose header was lost, is a whole header
    ///  further on, about twice the gap. Noise in the gap counts only for its time, not for the bits it makes.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM turns the motor off between a file's blocks while it makes the next, and the tape does not move then,
    ///   here or on a recorder whose REM jack the motor drives. A recording made with the recorder running regardless
    ///   holds that time too, and a block made more than half a gap's time later is not taken as the file's.
    ///  </para>
    /// </remarks>
    internal static long NextBlockCycles => GapCycles * 3 / 2;

    // A half cycle shorter than a 1800 Hz cycle's is a 1's.
    private const int Threshold = Trs80Model100Tape.ClockHertz / 1800 / 2;

    /// <summary>
    ///  Makes a tape of files, one after another.
    /// </summary>
    /// <param name="files">The files.</param>
    /// <returns>The tape, starting low with the motor's wait.</returns>
    /// <exception cref="ArgumentException">
    ///  A file's name or kind is not a tape file's, or its bytes are not as RAM holds such a file: a <c>.BA</c> file's
    ///  lines without their zero link (an ASCII listing has none), or of no bytes or more than 65535, or a <c>.CO</c>
    ///  file shorter than its header's length.
    /// </exception>
    public static Trs80Model100Tape ToTape(IEnumerable<Trs80Model100TapeFile> files) => ToTape(files, endWholeText: true);

    /// <summary>
    ///  Makes a tape of files, with or without the block of <c>$1A</c> after a text of whole blocks, which the ROM's
    ///  <c>CLOSE</c> leaves out.
    /// </summary>
    /// <param name="files">The files.</param>
    /// <param name="endWholeText">Whether a text of whole blocks gets a block of <c>$1A</c> after it.</param>
    /// <returns>The tape.</returns>
    public static Trs80Model100Tape ToTape(IEnumerable<Trs80Model100TapeFile> files, bool endWholeText)
    {
        ArgumentNullException.ThrowIfNull(files);
        List<int> halves = [];
        foreach (Trs80Model100TapeFile file in files)
        {
            ArgumentNullException.ThrowIfNull(file);
            Write(halves, file, NameBytes(file.Name), endWholeText);
        }

        return new Trs80Model100Tape(startsHigh: false, halves);
    }

    /// <summary>
    ///  Makes a tape of a file with the name that one on a tape has, as it is there.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The six bytes of the name.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="ArgumentException">The file's kind or bytes are not a tape file's.</exception>
    internal static Trs80Model100Tape ToTape(Trs80Model100TapeFile file, byte[] name)
    {
        List<int> halves = [];
        Write(halves, file, name, endWholeText: true);
        return new(startsHigh: false, halves);
    }

    private static byte[] NameBytes(string name) => Encoding.ASCII.GetBytes(CheckName(name).PadRight(NameLength));

    /// <summary>
    ///  Reads the files from a tape: each header whose checksum holds, with the data after it.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>
    ///  The files, in the tape's order; a file whose data, or any of a text's blocks, is cut short or fails its
    ///  checksum is left out.
    /// </returns>
    public static IReadOnlyList<Trs80Model100TapeFile> FromTape(Trs80Model100Tape tape) =>
        [.. Find(tape).Where(found => found.IsWhole).Select(found => found.File)];

    /// <summary>
    ///  Finds the files on a tape, also those whose data does not read, and where they are.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The files, in the tape's order.</returns>
    internal static IReadOnlyList<Trs80Model100Recording> Find(Trs80Model100Tape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        (List<bool> bits, List<long> ends) = Bits(tape.HalfCycles);
        BitReader reader = new(bits, ends);
        List<Trs80Model100Recording> files = [];
        bool others = false;
        while (reader.NextBlock())
        {
            // A block that is not a good header, garbled or a data block, is passed over for the next.
            long start = reader.LeaderStart();
            if (reader.Bytes(1 + NameLength + HeaderFields + 1) is not { } header
                || header[0] is not (BasicKind or TextKind or MachineKind)
                || !Sums(header.AsSpan(1)))
            {
                // After a file that does not read, they are its own.
                if (files.Count == 0) { others = true; }
                else if (files[^1].IsWhole) { files[^1] = files[^1] with { HasOthers = true }; }
                continue;
            }

            string name = Encoding.ASCII.GetString(header, 1, NameLength).TrimEnd(' ');
            ReadOnlySpan<byte> fields = header.AsSpan(1 + NameLength, HeaderFields);
            int resume = reader.Position;
            long headerEnd = reader.ZerosEnd(9 * TrailingZeros, 4 * ZeroHalf);
            (string extension, byte[]? bytes) = header[0] switch
            {
                BasicKind => ("BA", ReadBasic(reader, fields)),
                MachineKind => ("CO", ReadMachine(reader, fields)),
                _ => ("DO", ReadText(reader))
            };

            // When its data is not there, the next header may be.
            if (bytes is null) { reader.Position = resume; }
            files.Add(new(new(name, extension, bytes ?? fields.ToArray()), bytes is not null, start, headerEnd, header[1..(1 + NameLength)])
            {
                HasOthers = others
            });

            others = false;
        }

        return files;
    }

    private static byte[]? ReadBasic(BitReader reader, ReadOnlySpan<byte> fields)
    {
        int length = fields[2] | (fields[3] << 8);
        return Data(reader, length) is { } lines ? [.. lines, 0, 0] : null;
    }

    private static byte[]? ReadMachine(BitReader reader, ReadOnlySpan<byte> fields)
    {
        int length = fields[2] | (fields[3] << 8);
        return Data(reader, length) is { } bytes ? [.. fields[..6], .. bytes] : null;
    }

    // A text's blocks, to the first $1A. The ROM's CLOSE writes no block of $1A after a text of whole blocks, so one ends
    // too where no data block follows within NextBlockCycles; a data block that fails its checksum or is cut short is
    // damage, which leaves the file out.
    private static byte[]? ReadText(BitReader reader)
    {
        List<byte> text = [];
        int blocks = 0;
        while (true)
        {
            int before = reader.Position;
            (byte[]? block, bool damaged) = NextData(reader, TextBlock, NextBlockCycles);
            if (damaged) { return null; }
            if (block is null)
            {
                reader.Position = before;
                return blocks == 0 ? null : [.. text, EndOfText];
            }

            blocks++;
            int end = Array.IndexOf(block, EndOfText);
            if (end >= 0)
            {
                text.AddRange(block.AsSpan(0, end));
                return [.. text, EndOfText];
            }

            text.AddRange(block);
        }
    }

    // A data block's bytes, or null for none or a damaged one.
    private static byte[]? Data(BitReader reader, int length) => NextData(reader, length, NextBlockCycles).Bytes;

    // The next data block, its sync within so many CPU cycles of here: its bytes, after its mark, with a checksum that
    // holds. A sync whose mark is not a data block's, such as one noise makes by chance or another file's header, is
    // passed over for the next. None is there when no data block's sync is near enough; one is damaged when its mark
    // is a data block's but its bytes are cut short or fail their checksum.
    private static (byte[]? Bytes, bool Damaged) NextData(BitReader reader, int length, long within)
    {
        int from = reader.Position;
        while (reader.NextBlock() && reader.Cycles(from, reader.Position) <= within)
        {
            int after = reader.Position;
            if (reader.Bytes(1) is [DataMark])
            {
                return reader.Bytes(length + 1) is { } block && Sums(block) ? (block[..^1], false) : (null, true);
            }

            reader.Position = after;
        }

        return (null, false);
    }

    // Whether bytes and the checksum after them add to 0.
    private static bool Sums(ReadOnlySpan<byte> bytes)
    {
        byte sum = 0;
        foreach (byte value in bytes) { sum += value; }
        return sum == 0;
    }

    private static void Write(List<int> halves, Trs80Model100TapeFile file, byte[] name, bool endWholeText)
    {
        byte[] bytes = file.Bytes;
        byte[] fields = new byte[HeaderFields];
        switch (file.Extension.ToUpperInvariant())
        {
            case "BA":
            {
                if (BasicLength(bytes) is not int length)
                {
                    throw new ArgumentException(
                        $"{file.Name}.BA's lines do not end with the zero link, as an ASCII listing's or a cut-short file's do not.",
                        nameof(file));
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
                // Bytes past the header's length, such as XMODEM's padding, are left out.
                int length = bytes.Length < 6 ? -1 : bytes[2] | (bytes[3] << 8);
                if (length < 0 || bytes.Length - 6 < length)
                {
                    throw new ArgumentException($"{file.Name}.CO is shorter than its header's length.", nameof(file));
                }

                bytes.AsSpan(0, 6).CopyTo(fields);
                Header(halves, MachineKind, name, fields);
                Block(halves, bytes.AsSpan(6, length));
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
    ///  Makes the tape of a file's header alone, with another name.
    /// </summary>
    /// <param name="found">The file.</param>
    /// <param name="name">Its new name.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="ArgumentException">The name is not a tape file's.</exception>
    internal static Trs80Model100Tape Header(Trs80Model100Recording found, string name)
    {
        // A program's length is in the third and fourth bytes, and in a machine-language one's own.
        byte[] fields = new byte[HeaderFields];
        byte[] bytes = found.File.Bytes;
        byte kind = MachineKind;
        switch (found.File.Extension)
        {
            case "BA":
                kind = BasicKind;
                int length = found.IsWhole ? bytes.Length - 2 : bytes[2] | (bytes[3] << 8);
                fields[2] = (byte)length;
                fields[3] = (byte)(length >> 8);
                break;
            case "DO":
                kind = TextKind;
                break;
            default:
                bytes.AsSpan(0, 6).CopyTo(fields);
                break;
        }

        List<int> halves = [];
        Header(halves, kind, NameBytes(name), fields);
        return new(startsHigh: false, halves);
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

    /// <summary>
    ///  Tells whether bytes are a <c>.BA</c> file as RAM holds it, its lines and the zero link after them.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>Whether they are, with at least one line and nothing after the link.</returns>
    internal static bool IsProgram(ReadOnlySpan<byte> bytes) =>
        BasicLength(bytes) is > 0 and <= ushort.MaxValue and int length && length == bytes.Length - 2;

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
    private static void Header(List<int> halves, byte kind, byte[] name, ReadOnlySpan<byte> fields)
    {
        byte[] bytes = new byte[NameLength + HeaderFields];
        name.CopyTo(bytes, 0);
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

    // The tape's bits, and the CPU cycles at the end of each: two half cycles alike are a cycle, short a 1 and long a 0;
    // a half that does not pair with the next is passed over, so the reading finds its way back to the cycles.
    private static (List<bool> Bits, List<long> Ends) Bits(IReadOnlyList<int> halves)
    {
        List<bool> bits = [];
        List<long> ends = [];
        long time = 0;
        int index = 0;
        while (index + 1 < halves.Count)
        {
            bool shortFirst = halves[index] < Threshold;
            if (shortFirst != halves[index + 1] < Threshold)
            {
                time += halves[index];
                index++;
                continue;
            }

            time += (long)halves[index] + halves[index + 1];
            bits.Add(shortFirst);
            ends.Add(time);
            index += 2;
        }

        return (bits, ends);
    }

    // The CPU cycles of a block's gap as CSAVE writes it: the 20 zeros after a checksum, the motor's wait, the leader
    // and the sync.
    private static long Gap()
    {
        List<int> halves = [];
        for (int zero = 0; zero < TrailingZeros; zero++) { DataByte(halves, 0); }
        LeaderAndSync(halves);
        return halves.Sum(half => (long)half);
    }
}
