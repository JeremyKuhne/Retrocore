// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media;

/// <summary>
///  A code file of the UCSD p-System's version IV.0, read-only: its segments, their procedures and the units they use.
/// </summary>
/// <remarks>
///  <para>
///   From chapter 2 of the p-System's Internal Architecture guide (SofTech Microsystems 0400101:02A). The first block
///   is a segment dictionary of 16 slots, and names the block of the next one, or 0. For each slot it has the code's
///   block and length in words (bytes 0-63), its name (64-191), its kind (192-223), the block of a unit's interface
///   text (224-255), its number and machine type (256-287), and either the size of its global variables and of its
///   list of references, for an outer segment, or the name of its program or unit (288-415). The last word is 1, so
///   that it tells which byte of a word is first; each segment has such a word too.
///  </para>
///  <para>
///   A segment starts with the offsets, in words, of its procedure dictionary and of the end of its relocation list,
///   then its name, the word 1, and the offset of its constants. The procedure dictionary has the number of
///   procedures, and below it a word for each, with the offset of its Data_Size, or 0 for one that isn't linked. The
///   word before Data_Size, Exit_IC, is where the code that returns is, and the code follows Data_Size, which is
///   negative when that is native code.
///  </para>
///  <para>
///   In an assembled segment that isn't linked yet a native procedure can have a relocation list of its own, after its
///   code, and its Exit_IC is then the offset, in words, of the list's last word, from which it is read down.
///  </para>
/// </remarks>
public sealed class PSystemCodeFile
{
    private const int BlockSize = 512;
    private const int Slots = 16;
    private const int NextDictionary = 416;
    private const int ByteSex = 510;
    private const int MaximumProcedures = 255;

    // Below this are the segment's own words, up to its size of real numbers and part number.
    private const int SegmentHeader = 22;

    private PSystemCodeFile(IReadOnlyList<PSystemSegment> segments) => Segments = segments;

    /// <summary>
    ///  Gets the segments the dictionaries name, in their order.
    /// </summary>
    public IReadOnlyList<PSystemSegment> Segments { get; }

    /// <summary>
    ///  Says whether a file is a IV.0 code file: whether the segments its first dictionary names have those names.
    /// </summary>
    /// <param name="data">The file's contents.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsCodeFile(ReadOnlySpan<byte> data)
    {
        if (data.Length < BlockSize || Order(data[ByteSex..]) is not { } mostFirst) { return false; }

        bool any = false;
        for (int slot = 0; slot < Slots; slot++)
        {
            int start = Word(data, slot * 4) * BlockSize;
            if (Word(data, (slot * 4) + 2) == 0) { continue; }
            if (start == 0
                || start + SegmentHeader > data.Length
                || !data.Slice(start + 4, 8).SequenceEqual(data.Slice(64 + (slot * 8), 8)))
            {
                return false;
            }

            any = true;
        }

        return any;

        int Word(ReadOnlySpan<byte> from, int offset) => PSystemSegment.Word(from[offset..], mostFirst);
    }

    /// <summary>
    ///  Reads a code file.
    /// </summary>
    /// <param name="data">The file's contents.</param>
    /// <returns>The code file.</returns>
    /// <exception cref="InvalidDataException">The file is not a IV.0 code file, or is damaged.</exception>
    public static PSystemCodeFile Read(ReadOnlySpan<byte> data)
    {
        List<PSystemSegment> segments = [];
        HashSet<int> read = [];
        int block = 0;
        do
        {
            int start = block * BlockSize;
            if (start + BlockSize > data.Length || !read.Add(block))
            {
                throw new InvalidDataException($"The segment dictionary is not in the file at block {block}.");
            }

            ReadOnlySpan<byte> dictionary = data.Slice(start, BlockSize);
            if (Order(dictionary[ByteSex..]) is not { } mostFirst)
            {
                throw new InvalidDataException(
                    $"The segment dictionary at block {block} does not end with the word 1, as a IV.0 one does.");
            }

            for (int slot = 0; slot < Slots; slot++)
            {
                if (Segment(data, dictionary, slot, mostFirst) is { } segment) { segments.Add(segment); }
            }

            block = PSystemSegment.Word(dictionary[NextDictionary..], mostFirst);
        }
        while (block != 0);

        return new(segments);
    }

    /// <summary>
    ///  Finds the name of the segment a segment's code calls by a number.
    /// </summary>
    /// <param name="segment">The segment.</param>
    /// <param name="number">The number.</param>
    /// <returns>The name, or null when the file doesn't have it.</returns>
    public string? NameOf(PSystemSegment segment, int number)
    {
        ArgumentNullException.ThrowIfNull(segment);

        // The numbers are those of the program or unit: its own segments', and those of the units its outer one uses.
        foreach (PSystemSegment other in Segments)
        {
            if (other.Owner != segment.Owner) { continue; }
            if (other.Number == number) { return other.Name; }
            if (other.References.TryGetValue(number, out string? name)) { return name; }
        }

        // The operating system's is 1 to all.
        return number == 1 ? "KERNEL" : null;
    }

    // Which byte of a word that is 1 is first, or null when it isn't.
    private static bool? Order(ReadOnlySpan<byte> data) => (data[0], data[1]) switch
    {
        (0, 1) => true,
        (1, 0) => false,
        _ => null
    };

    private static PSystemSegment? Segment(
        ReadOnlySpan<byte> data,
        ReadOnlySpan<byte> dictionary,
        int slot,
        bool mostFirst)
    {
        PSystemSegmentKind kind = (PSystemSegmentKind)(Word(dictionary, 192 + (slot * 2)) & 7);
        if (kind == PSystemSegmentKind.None) { return null; }

        string name = Name(dictionary.Slice(64 + (slot * 8), 8));
        int information = Word(dictionary, 256 + (slot * 2));
        ReadOnlySpan<byte> family = dictionary.Slice(288 + (slot * 8), 8);
        bool outer = kind is PSystemSegmentKind.Program or PSystemSegmentKind.Unit;

        int start = Word(dictionary, slot * 4) * BlockSize;
        int length = Word(dictionary, (slot * 4) + 2) * 2;
        if (start + length > data.Length)
        {
            throw new InvalidDataException($"Segment {name} runs past the end of the file.");
        }

        ReadOnlySpan<byte> code = data.Slice(start, length);
        int constants = 0;
        bool order = mostFirst;
        IReadOnlyList<PSystemProcedure> procedures = [];
        Dictionary<int, string> references = [];
        HashSet<int> relocations = [];
        if (length != 0)
        {
            if (length < SegmentHeader || start == 0) { throw Damaged(name); }

            order = Order(code[12..]) ?? throw Damaged(name);
            constants = PSystemSegment.Word(code[14..], order) * 2;
            int list = PSystemSegment.Word(code[2..], order) * 2;
            if (list != 0) { Relocate(code, list, order, relocations, name); }
            bool linked = kind != PSystemSegmentKind.Separate;
            procedures = Procedures(code, order, constants, linked ? null : relocations, name);
            if (outer)
            {
                int end = Math.Min(data.Length, start + length + (Word(family, 2) * 2));
                references = References(data[(start + length)..end]);
            }
        }

        return new()
        {
            Name = name,
            Number = information & 0xFF,
            Kind = kind,
            MachineType = (PSystemMachineType)((information >> 8) & 0xF),
            Owner = outer ? name : Name(family),
            DataSize = outer ? Word(family, 0) : 0,
            Code = code.ToArray(),
            MostSignificantFirst = order,
            Constants = constants,
            Procedures = procedures,
            References = references,
            Relocations = relocations
        };

        int Word(ReadOnlySpan<byte> from, int offset) => PSystemSegment.Word(from[offset..], mostFirst);
    }

    // Reads the procedures, and for a segment that isn't linked the relocations of each.
    private static List<PSystemProcedure> Procedures(
        ReadOnlySpan<byte> code,
        bool mostFirst,
        int constants,
        HashSet<int>? relocations,
        string name)
    {
        int dictionary = Word(code, 0) * 2;
        if (dictionary < SegmentHeader || dictionary + 2 > code.Length) { throw Damaged(name); }

        int count = Word(code, dictionary);
        int lowest = dictionary - (count * 2);
        if (count > MaximumProcedures || lowest < SegmentHeader) { throw Damaged(name); }

        // A procedure's space ends where the next one's Exit_IC is, or the constants, or the dictionary's last word, or
        // before that at its own relocation list.
        List<int> starts = [lowest];
        if (constants != 0) { starts.Add(constants); }
        for (int number = 1; number <= count; number++)
        {
            int at = Word(code, dictionary - (number * 2)) * 2;
            if (at == 0) { continue; }
            if (at < SegmentHeader + 2 || at + 2 > lowest) { throw Damaged(name); }
            starts.Add(at - 2);
        }

        List<PSystemProcedure> procedures = [with(count)];
        for (int number = 1; number <= count; number++)
        {
            int at = Word(code, dictionary - (number * 2)) * 2;
            if (at == 0) { continue; }

            int size = (short)Word(code, at);
            bool native = size < 0;
            int exit = Word(code, at - 2);
            int entry = at + 2;
            int end = starts.Where(start => start >= entry).Min();
            if (native && relocations is not null && exit != 0)
            {
                end = Math.Min(end, Relocate(code, exit * 2, mostFirst, relocations, name));
                if (end < entry) { throw Damaged(name); }
            }
            else if (!native && (exit < entry || exit >= end)) { throw Damaged(name); }

            procedures.Add(new(number, entry, native ? 0 : exit, end, native ? 0 : size, native));
        }

        return procedures;

        int Word(ReadOnlySpan<byte> from, int offset) => PSystemSegment.Word(from[offset..], mostFirst);
    }

    // Adds a relocation list's offsets, and gets where the list starts. It goes down from its last word: for each
    // sublist its type, in the high byte as TI's files have it, the number of its offsets, and those. One of type 0,
    // with none, ends it.
    private static int Relocate(ReadOnlySpan<byte> code, int at, bool mostFirst, HashSet<int> offsets, string name)
    {
        while (Next(code) is int type && type >> 8 != 0)
        {
            for (int count = Next(code); count > 0; count--) { offsets.Add(Next(code)); }
        }

        _ = Next(code);
        return at + 2;

        int Next(ReadOnlySpan<byte> from)
        {
            if (at < SegmentHeader || at + 2 > from.Length) { throw Damaged(name); }
            int value = PSystemSegment.Word(from[at..], mostFirst);
            at -= 2;
            return value;
        }
    }

    // The units an outer segment uses, ten bytes each: a name and a number, up to a blank name. The guide packs the
    // number and a byte that is 0 into a word. It is the first byte in TI's files, though their words have the most
    // significant byte first, so take the one that isn't 0.
    private static Dictionary<int, string> References(ReadOnlySpan<byte> list)
    {
        Dictionary<int, string> references = [];
        for (; list.Length >= 10; list = list[10..])
        {
            string name = Name(list[..8]);
            if (name.Length == 0) { break; }
            references[list[8] != 0 ? list[8] : list[9]] = name;
        }

        return references;
    }

    private static string Name(ReadOnlySpan<byte> name) => Encoding.ASCII.GetString(name).TrimEnd(' ', '\0');

    private static InvalidDataException Damaged(string name) => new($"Segment {name} is damaged.");
}
