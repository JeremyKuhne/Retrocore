// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information
using System.Buffers.Binary;
using System.Globalization;
using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Touki.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Shows a file as the instructions of its machine's processor, where the file's own form says that its bytes load.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="CodeMap"/> follows each block of bytes from where it starts, to tell its instructions from its data.
///   Bytes that it can't tell are read one instruction after another, and are <c>.byte</c> when they are no documented
///   one.
///  </para>
/// </remarks>
internal static class CodeListing
{
    // The address that a CP/M program loads at.
    private const int TransientArea = 0x0100;

    // The one that a ProDOS system program loads at, whatever its auxiliary type.
    private const int SystemProgram = 0x2000;

    private const string Motorola = "68000";

    // ProDOS's own type and SOS's, an interpreter among them. One disk can start both, and hold both's files.
    private const int ProDosSystemFile = 0xFF;
    private const int SosSystemFile = 0x0C;

    // An OS-9 module's header, and the place in it of where the module starts.
    private const int ModuleHeader = 13;
    private const int ModuleStart = 9;

    // How many of an instruction's bytes are shown in their column, which the longest of the processors' fit in, and the
    // 68000's.
    private const int BytesShown = 5;
    private const int WideBytesShown = 10;

    // How many bytes of data are on a line, which their column has room for.
    private const int DataShown = 4;

    /// <summary>
    ///  Shows a file's instructions.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents, as its volume reads them.</param>
    /// <returns>The preview, which names the processor.</returns>
    /// <exception cref="NotSupportedException">The file system says nothing of the processor.</exception>
    internal static FilePreview Of(string fileSystem, MediaFile file, byte[] contents)
    {
        (InstructionSet set, string name) = Processor(fileSystem, file);
        (List<LoadedBlock> blocks, int? entry) = Blocks(fileSystem, file, contents);

        // The 68000 has a longer address, and its instructions are words.
        bool isWide = name == Motorola;
        int last = isWide ? 0xFF_FFFF : 0xFFFF;
        string digits = isWide ? "X6" : "X4";
        int shown = isWide ? WideBytesShown : BytesShown;
        using ValueStringBuilder text = new(stackalloc char[256]);
        List<CodeKind> kinds = [];
        Span<char> written = stackalloc char[Disassembler.InstructionTextBufferSize];
        foreach (List<LoadedBlock> run in Runs(blocks))
        {
            if (text.Length != 0)
            {
                text.Append('\n');
                kinds.Add(CodeKind.Unsure);
            }

            byte[] bytes = Bytes(run, contents);
            int address = run[0].Address;

            // The instruction that the program starts at is not in the middle of another.
            int? first = Into(entry, address, bytes.Length, last);
            foreach ((int at, int size, DisassembledInstruction? decoded, CodeKind kind) in Decode(bytes, address, set, Unit(name), first, []))
            {
                int here = (address + at) & last;
                if (here == entry)
                {
                    text.Append("; Starts here\n");
                    kinds.Add(kind);
                }

                kinds.Add(kind);
                text.Append(here.ToString(digits, CultureInfo.InvariantCulture));
                text.Append(' ');
                for (int index = 0; index < shown; index++)
                {
                    text.Append(index < size ? $" {bytes[at + index]:X2}" : "   ");
                }

                text.Append("  ");
                if (decoded is { } instruction && instruction.TryFormat(written, out int length))
                {
                    text.Append(written[..length]);
                }
                else
                {
                    text.Append(Data(bytes.AsSpan(at, size), isWide));
                }

                text.Append('\n');
            }
        }

        return new(FilePreviewKind.Code, text.ToString(), name) { CodeKinds = kinds };
    }

    /// <summary>
    ///  Lists all of a file's bytes in their order in it, for one who edits them: the instructions, and byte by byte those
    ///  that are none, such as a header's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents, as they are being edited.</param>
    /// <param name="starts">The places in the contents where an instruction starts, whatever is before it.</param>
    /// <returns>The file's lines, and where the bytes of each address are in it.</returns>
    /// <exception cref="NotSupportedException">The file system says nothing of the processor.</exception>
    internal static (IEnumerable<CodeLine> Lines, Func<int, int?> OffsetOf) Lines(
        string fileSystem,
        MediaFile file,
        byte[] contents,
        IReadOnlySet<int> starts)
    {
        (InstructionSet set, string name) = Processor(fileSystem, file);
        (List<LoadedBlock> blocks, int? entry) = Blocks(fileSystem, FilePreview.AsEdited(fileSystem, file, contents), contents);
        return (All(), address =>
        {
            foreach (LoadedBlock block in blocks)
            {
                if (address >= block.Address && address < block.Address + block.Length)
                {
                    return block.Offset + address - block.Address;
                }
            }

            return null;
        });

        IEnumerable<CodeLine> All()
        {
            bool isWide = name == Motorola;
            int next = 0;
            foreach (List<LoadedBlock> run in Runs(blocks))
            {
                byte[] bytes = Bytes(run, contents);
                int piece = 0;
                int before = 0;
                foreach ((int at, int size, DisassembledInstruction? decoded, CodeKind kind) in
                    Decode(bytes, run[0].Address, set, Unit(name), Into(entry, run[0].Address, bytes.Length, isWide ? 0xFF_FFFF : 0xFFFF), Marks(run)))
                {
                    for (int each = at; each < at + size;)
                    {
                        while (each >= before + run[piece].Length) { before += run[piece++].Length; }
                        int offset = run[piece].Offset + each - before;
                        for (; next < offset; next++) { yield return Plain(next); }

                        // An instruction with another record's header in its middle is on the line of its first bytes.
                        int here = Math.Min(at + size - each, before + run[piece].Length - each);
                        DisassembledInstruction? shown = each == at ? decoded : null;
                        string text = shown?.ToString() ?? Data(contents.AsSpan(offset, here), isWide);
                        int address = (run[0].Address + each) & (isWide ? 0xFF_FFFF : 0xFFFF);
                        yield return new(offset, here, text, shown, address, kind);
                        each += here;
                        next = offset + here;
                    }
                }
            }

            for (; next < contents.Length; next++)
            {
                yield return Plain(next);
            }
        }

        // Where the caller says that instructions start, by their places in the run.
        List<int> Marks(List<LoadedBlock> run)
        {
            List<int> marks = [];
            int length = 0;
            foreach (LoadedBlock block in run)
            {
                foreach (int start in starts)
                {
                    int into = start - block.Offset;
                    if (into >= 0 && into < block.Length) { marks.Add(length + into); }
                }

                length += block.Length;
            }

            return marks;
        }

        CodeLine Plain(int offset) => new(offset, Size: 1, Data(contents.AsSpan(offset, 1), isWide: false), Instruction: null, Address: null, CodeKind.Data);
    }

    /// <summary>
    ///  Finds the nearest instruction of a kind from a place on, and then around from the other end.
    /// </summary>
    /// <param name="lines">The file's lines, as <see cref="Lines"/> gives them.</param>
    /// <param name="length">How many bytes the file has.</param>
    /// <param name="pattern">The instruction to find.</param>
    /// <param name="from">The place in the file to start at.</param>
    /// <param name="backward">Whether to look before it rather than after.</param>
    /// <returns>Its line, or <see langword="null"/> when there is none.</returns>
    internal static CodeLine? Find(IEnumerable<CodeLine> lines, int length, InstructionPattern pattern, int from, bool backward = false)
    {
        CodeLine? nearest = null;
        int distance = int.MaxValue;
        foreach (CodeLine line in lines)
        {
            // How far it is from there, around the ends.
            int away = backward ? from - line.Offset : line.Offset - from;
            if (away < 0) { away += length; }
            if (line.Instruction is null || away >= distance || !pattern.IsMatch(line.Text)) { continue; }
            nearest = line;
            distance = away;
        }

        return nearest;
    }

    /// <summary>
    ///  Finds the line that shows a byte.
    /// </summary>
    /// <param name="lines">The file's lines, as <see cref="Lines"/> gives them.</param>
    /// <param name="offset">The byte's place in the file.</param>
    /// <returns>The line's index, the last one's for a place past them, or -1 when there are none.</returns>
    internal static int LineAt(IReadOnlyList<CodeLine> lines, int offset)
    {
        int low = 0;
        int high = lines.Count - 1;
        while (low < high)
        {
            int middle = (low + high + 1) / 2;
            if (lines[middle].Offset <= offset) { low = middle; } else { high = middle - 1; }
        }

        return Math.Min(low, lines.Count - 1);
    }

    /// <summary>
    ///  Tells whether the file system says what processor a file's instructions are for.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it does.</returns>
    internal static bool Knows(string fileSystem, MediaFile file)
    {
        try
        {
            Processor(fileSystem, file);
            return true;
        }
        catch (NotSupportedException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Tells whether a file's processor keeps a word's high byte first.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it does, and not when the file system says nothing of the processor.</returns>
    internal static bool IsBigEndian(string fileSystem, MediaFile file)
    {
        try
        {
            return Processor(fileSystem, file).Name is Motorola or "6809" or "TMS 9900";
        }
        catch (NotSupportedException)
        {
            return false;
        }
    }

    // Bytes that are no instruction, two of the 68000's as a word.
    private static string Data(ReadOnlySpan<byte> bytes, bool isWide) => isWide && bytes.Length == 2
        ? $".word ${BinaryPrimitives.ReadUInt16BigEndian(bytes):X4}"
        : $".byte {string.Join(',', bytes.ToArray().Select(value => $"${value:X2}"))}";

    private static (InstructionSet Set, string Name) Processor(string fileSystem, MediaFile file)
    {
        // A disk of both systems does not say which its binary files are for, so they go by the one the volume is named for.
        (string set, string name) = fileSystem switch
        {
            "ProDOS" or "SOS" when file.TypeCode == ProDosSystemFile => ("Rockwell65C02", "65C02"),
            "ProDOS" when file.TypeCode != SosSystemFile => ("Rockwell65C02", "65C02"),
            "ProDOS" or "DOS 3.2" or "DOS 3.3" or "SOS" or "Acorn DFS" or "Acorn ADFS" or "Acorn tape" or "Apple-1 tape" => ("Mos6502", "6502"),
            _ when FilePreview.IsRsDos(fileSystem) || FilePreview.IsDragonDos(fileSystem) || fileSystem == "OS-9" => ("M6809", "6809"),
            "TRS-80 Level I tape" or "MSX-DOS" => ("Z80", "Z80"),
            "FAT12" or "FAT16" or "Lisa" => ("M68000", Motorola),
            "CP/M (Altair)" or "CP/M (Altair Minidisk)" or "CP/M (8-inch)" or "Altair tape" => ("I8080", "8080"),
            _ when FilePreview.IsModel100(fileSystem) => ("I8085", "8085"),
            _ when FilePreview.IsCommodore(fileSystem) || FilePreview.IsAtari(fileSystem) => ("Mos6502", "6502"),
            _ when FilePreview.IsCpm(fileSystem) => ("Z80", "Z80"),
            _ when TextConversion.FamilyOf(fileSystem) is TextFamily.Ldos or TextFamily.Trsdos6 or TextFamily.Adam => ("Z80", "Z80"),
            _ when FilePreview.IsTi99(fileSystem) => ("TMS9900", "TMS 9900"),
            "" => throw new NotSupportedException("Only the files on a disk image are shown as instructions."),
            _ => throw new NotSupportedException($"Retrocore does not show {fileSystem} files as instructions.")
        };

        return (CpuCatalog.Get(set), name);
    }

    // The bytes that the file loads, each block with its address, and where the program starts when the file says so.
    private static (List<LoadedBlock> Blocks, int? Entry) Blocks(
        string fileSystem,
        MediaFile file,
        byte[] contents)
    {
        if (FilePreview.IsRsDos(fileSystem) && MachineLanguage(contents) is { } program)
        {
            return program;
        }

        if (TextConversion.FamilyOf(fileSystem) is TextFamily.Ldos or TextFamily.Trsdos6)
        {
            try
            {
                (List<(int Address, int Offset, int Length)> loaded, int start) = LoadModule.Records(contents);
                if (loaded.Count != 0)
                {
                    return ([.. loaded.Select(block => new LoadedBlock(block.Address, block.Offset, block.Length))], start);
                }
            }
            catch (InvalidDataException)
            {
                // Not a program: its bytes from 0.
            }
        }

        if (fileSystem is "FAT12" or "FAT16" && StProgram.IsProgram(contents))
        {
            try
            {
                // Its code, before GEMDOS adds where it is to its addresses.
                int code = (int)new StProgram(contents).TextLength;
                return ([new(0, StProgram.HeaderLength, code)], 0);
            }
            catch (InvalidDataException)
            {
                // Cut short, or data that starts as a program does: its bytes from 0.
            }
        }

        if (FilePreview.IsAtari(fileSystem) && Segments(contents) is { } segments)
        {
            return segments;
        }

        // SmartBASIC's BSAVE puts a header with the address before the bytes.
        if (FilePreview.IsAdam(fileSystem) && file.Address is { } loads && contents.Length > FilePreview.AdamHeader)
        {
            return ([After(FilePreview.AdamHeader, (int)loads)], (int)loads);
        }

        if (FilePreview.IsDragonDos(fileSystem) && file.Address is { } dragon && contents.Length > DragonDosProgram.HeaderLength)
        {
            return ([After(DragonDosProgram.HeaderLength, (int)dragon)], (int?)file.ExecutionAddress);
        }

        // An OS-9 module runs at any address. All of it lists, as its name and data can be anywhere, with where it starts.
        if (fileSystem == "OS-9" && file.Type == "module" && contents.Length > ModuleHeader)
        {
            int start = BinaryPrimitives.ReadUInt16BigEndian(contents.AsSpan(ModuleStart));
            return ([After(0, 0)], start < contents.Length ? start : null);
        }

        // The Editor/Assembler's programs have their address in a header too, and start at their first byte.
        if (FilePreview.IsTi99(fileSystem) && file.Address is { } header && contents.Length > FilePreview.Ti99Header)
        {
            return ([After(FilePreview.Ti99Header, (int)header)], (int)header);
        }

        // A .CO file has where its bytes load, how many they are and where they start before them.
        if (FilePreview.IsModel100(fileSystem)
            && file.Name.EndsWith(".CO", StringComparison.OrdinalIgnoreCase)
            && contents.Length > 6
            && BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(2)) is var length
            && length <= contents.Length - 6)
        {
            return (
                [new(BinaryPrimitives.ReadUInt16LittleEndian(contents), 6, length)],
                BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(4)));
        }

        bool isCommand = FilePreview.IsCpm(fileSystem)
            ? file.Type.Equals("COM", StringComparison.OrdinalIgnoreCase)
            : fileSystem == "MSX-DOS" && file.Name.EndsWith(".COM", StringComparison.OrdinalIgnoreCase);

        if (isCommand)
        {
            return ([After(0, TransientArea)], TransientArea);
        }

        if (fileSystem is "ProDOS" or "SOS" && file.TypeCode == ProDosSystemFile)
        {
            return ([After(0, SystemProgram)], SystemProgram);
        }

        if (fileSystem is "ProDOS" or "SOS" && file.TypeCode == SosSystemFile)
        {
            try
            {
                SosInterpreterFile interpreter = SosInterpreterFile.Read(contents);

                // Its label, its header with the count before it, and its address and length come first.
                int code = 8 + 2 + interpreter.Header.Length + 4;
                return ([new(interpreter.LoadAddress, code, interpreter.Code.Length)], interpreter.LoadAddress);
            }
            catch (InvalidDataException)
            {
                // Another system file, such as SOS.DRIVER.
            }
        }

        // A Commodore program's first two bytes are its address.
        int skipped = FilePreview.IsCommodore(fileSystem) && file.Type == "PRG" ? Math.Min(2, contents.Length) : 0;
        int first = (int)(FilePreview.FirstAddress(fileSystem, file) + skipped) & 0xFFFF;
        return ([After(skipped, first)], (int?)file.ExecutionAddress & 0xFFFF);

        // All that is after a header.
        LoadedBlock After(int offset, int address) => new(address, offset, contents.Length - offset);
    }

    // Blocks that each go on from the one before are one run, as a file's records can end inside an instruction.
    private static List<List<LoadedBlock>> Runs(List<LoadedBlock> blocks)
    {
        List<List<LoadedBlock>> runs = [];
        foreach (LoadedBlock block in blocks)
        {
            if (runs is [.., [.., { } last] run] && last.Address + last.Length == block.Address)
            {
                run.Add(block);
            }
            else
            {
                runs.Add([block]);
            }
        }

        return runs;
    }

    // How many bytes a processor's instructions are a multiple of.
    private static int Unit(string processor) => processor is Motorola or "TMS 9900" ? 2 : 1;

    // Where an address is in the bytes that load at another one, or null when it is not in them.
    private static int? Into(int? address, int from, int length, int last) =>
        ((address - from) & last) is { } into && into < length ? into : null;

    // A run's instructions and data, from its start on. The program's entry and what the caller marks are places in the run
    // that a line starts at, whatever is before them.
    private static IEnumerable<(int At, int Size, DisassembledInstruction? Instruction, CodeKind Kind)> Decode(
        byte[] bytes,
        int address,
        InstructionSet set,
        int unit,
        int? entry,
        IReadOnlyCollection<int> marks)
    {
        HashSet<int> known = entry is { } first ? [first, .. marks] : [.. marks];
        CodeMap map = CodeMap.Of(bytes, address, set, unit, entry, known);
        uint mask = set.AddressMask;
        for (int at = 0; at < bytes.Length;)
        {
            CodeKind kind = map[at];
            int size;
            if (kind == CodeKind.Data)
            {
                size = 1;
                int longest = Math.Min(DataShown, bytes.Length - at);
                while (size < longest
                    && map[at + size] == kind
                    && !map.Used.Contains(at + size)
                    && !known.Contains(at + size))
                {
                    size++;
                }


                yield return (at, size, null, kind);
                at += size;
                continue;
            }

            bool decodes = Disassembler.TryDecode(bytes.AsSpan(at), (uint)(address + at) & mask, set, out DisassembledInstruction instruction);
            decodes = decodes && !instruction.IsUndocumented;

            // Data can end at an odd place, where no word starts unless the caller says so.
            bool isKnown = known.Contains(at);
            if (at % unit != 0 && !isKnown) { decodes = false; }
            for (int inside = 1; decodes && inside < instruction.Size; inside++)
            {
                decodes = (isKnown || (map[at + inside] != CodeKind.Data && !map.IsStart(at + inside))) && !known.Contains(at + inside);
            }

            // What is no instruction is as long as the shortest one, when no other starts in it.
            size = decodes ? instruction.Size : Math.Min(unit, bytes.Length - at);
            bool isCut = (at & 1) != 0 || (size > 1 && (known.Contains(at + 1) || map[at + 1] != kind));
            if (!decodes && isCut) { size = 1; }
            yield return (at, size, decodes ? instruction : null, kind);
            at += size;
        }
    }

    private static byte[] Bytes(List<LoadedBlock> run, byte[] contents)
    {
        List<byte> bytes = [];
        foreach (LoadedBlock block in run) { bytes.AddRange(contents.AsSpan(block.Offset, block.Length)); }
        return [.. bytes];
    }

    // The blocks that LOADM loads, or null for a file that has not its form.
    private static (List<LoadedBlock> Blocks, int? Entry)? MachineLanguage(byte[] contents)
    {
        const int Header = 5;
        List<LoadedBlock> blocks = [];
        for (int at = 0; at + Header <= contents.Length;)
        {
            int length = BinaryPrimitives.ReadUInt16BigEndian(contents.AsSpan(at + 1));
            int address = BinaryPrimitives.ReadUInt16BigEndian(contents.AsSpan(at + 3));
            if (contents[at] == 0xFF) { return blocks.Count == 0 ? null : (blocks, address); }
            if (contents[at] != 0 || at + Header + length > contents.Length) { return null; }
            blocks.Add(new(address, at + Header, length));
            at += Header + length;
        }

        return null;
    }

    // The parts of an Atari's binary file, each after the addresses of its first byte and its last, with $FFFF before the
    // first and before any other. The one for $02E0 says where DOS starts the program.
    private static (List<LoadedBlock> Blocks, int? Entry)? Segments(byte[] contents)
    {
        const int Mark = 0xFFFF;
        const int RunAddress = 0x02E0;
        if (contents.Length < 6 || Word(0) != Mark) { return null; }
        List<LoadedBlock> blocks = [];
        int? entry = null;
        int offset = 0;
        while (offset + 4 <= contents.Length)
        {
            if (Word(offset) == Mark)
            {
                offset += 2;
                continue;
            }

            int first = Word(offset);
            int length = Word(offset + 2) - first + 1;
            offset += 4;
            if (length <= 0) { return null; }
            int there = Math.Min(length, contents.Length - offset);
            if (first == RunAddress && there >= 2)
            {
                entry = Word(offset);
            }
            else if (there != 0)
            {
                blocks.Add(new(first, offset, there));
            }

            offset += length;
        }

        return blocks.Count == 0 ? null : (blocks, entry);

        int Word(int at) => BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(at));
    }
}
