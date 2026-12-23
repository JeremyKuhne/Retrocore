// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Pascal;

namespace Retrocore.Hosting;

/// <summary>
///  Apple Pascal on a machine: finds the p-machine's interpreter in memory, notes its registers at each fetch, and
///  names the segments it runs from the code files on the disks in the drives.
/// </summary>
/// <remarks>
///  <para>
///   Nothing about Pascal is assumed until the interpreter's fetch is found, so a machine that never runs Pascal
///   pays only for an occasional look for it.
///  </para>
/// </remarks>
internal sealed class ApplePascalRuntime : PascalRuntime
{
    private readonly Func<ushort, byte> _peek;
    private readonly IReadOnlyList<Func<ushort, byte>> _views;
    private readonly (int Start, int End) _range;
    private readonly bool _extended;
    private readonly Func<ushort> _zeroPage;
    private readonly Func<byte>? _codeBank;
    private readonly Func<IEnumerable<WozDisk>> _disks;
    private readonly Func<ulong> _cycles;
    private readonly PascalCodeLibrary _library = new();
    private readonly List<(string File, PascalListing Listing)> _listings = [];

    // When the interpreter's fetch was last seen, and when its bytes were first found missing since.
    private ulong _lastFetch;
    private ulong? _missingSince;
    private int _generation;

    // The disks the library was read from, each with its version, to read them again once one changes.
    private List<(WozDisk Disk, long Version)>? _libraryDisks;

    /// <summary>
    ///  Constructs one.
    /// </summary>
    /// <param name="host">The processor the interpreter runs on.</param>
    /// <param name="name">The interpreter's name, such as <c>Apple III Pascal</c>.</param>
    /// <param name="memory">The memory the interpreter sees.</param>
    /// <param name="peek">Reads the memory the CPU sees.</param>
    /// <param name="views">
    ///  Other ways to read where the interpreter may be, which the CPU sees only while they are switched in, such as
    ///  the language card's two banks at <c>$D000</c>.
    /// </param>
    /// <param name="range">Where to look for the interpreter.</param>
    /// <param name="extended">Whether its pointers have X-bytes.</param>
    /// <param name="zeroPage">Gets where zero page is now.</param>
    /// <param name="disks">Gets the disks in the drives.</param>
    /// <param name="cycles">Gets the machine's cycle count.</param>
    /// <param name="codeBank">
    ///  Gets where code is read from at a fetch, for a machine whose interpreter can keep code apart from data, as
    ///  Apple Pascal 1.3 does in the IIe's auxiliary 64K.
    /// </param>
    internal ApplePascalRuntime(
        IDebugProcessor host,
        string name,
        IPascalMemory memory,
        Func<ushort, byte> peek,
        IReadOnlyList<Func<ushort, byte>> views,
        (int Start, int End) range,
        bool extended,
        Func<ushort> zeroPage,
        Func<IEnumerable<WozDisk>> disks,
        Func<ulong> cycles,
        Func<byte>? codeBank = null)
        : base(host, name, memory)
    {
        _peek = peek;
        _views = [peek, .. views];
        _range = range;
        _extended = extended;
        _zeroPage = zeroPage;
        _disks = disks;
        _cycles = cycles;
        _codeBank = codeBank;
    }

    /// <summary>
    ///  How long the interpreter's fetch may be missing, with no p-code run, before it counts as gone: a few seconds
    ///  of the machine's time, longer than SOS keeps the interpreter's bank switched out for a disk.
    /// </summary>
    internal const ulong LostCycles = 4_000_000;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Once <see cref="Scan"/> has found the interpreter's fetch, and until it lets it go, which it does only after
    ///   the fetch has been missing, and no p-code run, for <see cref="LostCycles"/>, so a bank switched out for a
    ///   while does not count. It changes only when <see cref="Scan"/> runs.
    ///  </para>
    /// </remarks>
    public override bool Active => Interpreter is not null;

    /// <summary>
    ///  Gets the interpreter, once found.
    /// </summary>
    internal PascalInterpreter? Interpreter { get; private set; }

    /// <summary>
    ///  Gets the registers at the last fetch, which name the p-code running.
    /// </summary>
    internal PascalRegisters? Registers { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The fetch must have been missing, with no p-code run, for <see cref="LostCycles"/> before it is let go.
    ///  </para>
    /// </remarks>
    internal override bool Scan()
    {
        if (Interpreter is { } known && _views.Any(view => PascalInterpreter.IsFetch(view, known.Fetch)))
        {
            _missingSince = null;
            return true;
        }

        if (_views.Select(view => PascalInterpreter.FindFetch(view, _range.Start, _range.End)).FirstOrDefault(found => found is not null) is { } fetch)
        {
            if (Interpreter?.Fetch != fetch) { Registers = null; }
            Interpreter = new PascalInterpreter(Name, fetch, Interpreter?.ZeroPage ?? 0, _extended, Interpreter?.CodeBank ?? 0);
            _missingSince = null;
            return true;
        }

        if (Interpreter is null) { return false; }

        // Its bank can be switched out for a while; it is gone only once missing for longer, with no p-code run.
        ulong now = _cycles();
        _missingSince ??= now;
        if (now - _missingSince.Value < LostCycles || now - _lastFetch < LostCycles) { return true; }

        Interpreter = null;
        Registers = null;
        _missingSince = null;
        return false;
    }

    /// <inheritdoc/>
    internal override void Reset() => Registers = null;

    /// <inheritdoc/>
    internal override bool AtFetch(ushort pc) =>
        Interpreter is { } interpreter && pc == interpreter.Fetch && _peek(pc) == 0xB1 && _peek((ushort)(pc + 1)) == 0x58;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Zero page is where the interpreter keeps it then.
    ///  </para>
    /// </remarks>
    internal override PascalFrame? ObserveFetch()
    {
        if (Interpreter is not { } interpreter) { return null; }
        ushort zeroPage = _zeroPage();
        byte codeBank = _codeBank?.Invoke() ?? 0;
        if (interpreter.ZeroPage != zeroPage || interpreter.CodeBank != codeBank)
        {
            Interpreter = interpreter = interpreter with { ZeroPage = zeroPage, CodeBank = codeBank };
        }

        PascalRegisters registers = PascalRegisters.Read(Memory, interpreter);
        Registers = registers;
        _lastFetch = _cycles();
        return PascalMachine.Frame(Memory, registers.Segment, registers.JumpTable, registers.Code, registers.Mark);
    }

    /// <inheritdoc/>
    internal override IReadOnlyList<PascalFrame> Frames() =>
        Interpreter is { } interpreter && Registers is { } registers ? PascalMachine.Frames(Memory, interpreter, registers) : [];

    /// <summary>
    ///  Finds the code file segment a frame's procedure belongs to, from the code files on the disks in the drives,
    ///  which it reads again when a disk has changed. Each look compares the segment's end with every code file's, as
    ///  another segment can be loaded where one was.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <returns>The file and segment, or null when no disk has it.</returns>
    internal (string File, PascalSegment Segment)? Segment(PascalFrame frame)
    {
        if (DisksChanged()) { ReadLibrary(); }
        return _library.Find(Memory, frame.Segment);
    }

    /// <inheritdoc/>
    internal override int FirstPcode(string name, PascalListingLine statement)
    {
        Refresh();
        if (_library.Segment(name, statement.Segment) is not { } segment
            || segment.Procedure(statement.Procedure) is not { IsNative: false } procedure)
        {
            return statement.Offset;
        }

        try
        {
            return PcodeDisassembler.Disassemble(segment, procedure)
                .FirstOrDefault(instruction => instruction.Offset - procedure.Entry >= statement.Offset) is { } first
                    ? first.Offset - procedure.Entry
                    : statement.Offset;
        }
        catch (InvalidDataException)
        {
            return statement.Offset;
        }
    }

    /// <inheritdoc/>
    internal override int Generation => _generation;

    /// <inheritdoc/>
    internal override bool Refresh()
    {
        if (!DisksChanged()) { return false; }
        ReadLibrary();
        return true;
    }

    /// <inheritdoc/>
    internal override IReadOnlyList<(string File, PascalListing Listing)> Listings
    {
        get
        {
            Refresh();
            return _listings;
        }
    }

    /// <inheritdoc/>
    internal override string? SegmentName(PascalFrame frame) => Segment(frame)?.Segment.Name;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The outer block's frame, whose locals are the program's globals: the one BASE names.
    ///  </para>
    /// </remarks>
    internal override PascalFrame? Globals(PascalFrame frame, IReadOnlyList<PascalFrame> frames) =>
        Registers is { } registers
            ? frames.FirstOrDefault(outer => outer.Mark.Address == registers.Base.Address)
            : null;

    /// <inheritdoc/>
    internal override PascalPointer? Mark => Registers?.Mark;

    /// <inheritdoc/>
    internal override IReadOnlyList<(string Name, PascalPointer Pointer)> NamedRegisters => Registers is { } registers
        ?
        [
            ("IPC", registers.Code),
            ("MP", registers.Mark),
            ("BASE", registers.Base),
            ("JTAB", registers.JumpTable),
            ("SEG", registers.Segment)
        ]
        : [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   On the Apple II, RAM below <c>$C000</c> is named by its bank, main or auxiliary, as Apple Pascal 1.3 keeps its
    ///   code in the auxiliary 64K and reads it with RAMRD on, so memory as the CPU maps it at a fetch is not where the
    ///   variables are. An Apple III pointer through an X-byte is nowhere the memory view shows.
    ///  </para>
    /// </remarks>
    internal override bool TryGetBank(PascalPointer pointer, out string? bank)
    {
        bank = Memory is Apple2PascalMemory && pointer.Address is >= 0x200 and < 0xC000
            ? pointer.Bank == 1 ? "aux" : "main"
            : null;

        return bank is not null || pointer.Bank == 0;
    }

    /// <inheritdoc/>
    internal override string? Instruction(PascalFrame frame)
    {
        int length = frame.JumpTable.Address + 2 - frame.Entry.Address;
        if (length is <= 0 or > 0x4000) { return null; }

        byte[] code = new byte[length];
        for (int index = 0; index < length; index++)
        {
            code[index] = Memory.Read((ushort)(frame.Entry.Address + index), frame.Entry.Bank);
        }

        // Word alignment counts from the segment's start, which is on a word boundary.
        int skew = frame.Entry.Address & 1;
        try
        {
            byte[] aligned = skew == 0 ? code : [0, .. code];
            PcodeInstruction instruction = PcodeDisassembler.Decode(aligned, frame.Offset + skew, frame.JumpTable.Address - frame.Entry.Address + skew);
            instruction = instruction with
            {
                Offset = instruction.Offset - skew,
                Targets = [.. instruction.Targets.Select(target => target < 0 ? target : target - skew)]
            };

            return instruction.ToString();
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    // Whether a disk has gone in, come out or been written since the library was read.
    private bool DisksChanged()
    {
        if (_libraryDisks is not { } read) { return true; }
        int count = 0;
        foreach (WozDisk disk in _disks())
        {
            if (count >= read.Count || read[count].Disk != disk || read[count].Version != disk.Version) { return true; }
            count++;
        }

        return count != read.Count;
    }

    private void ReadLibrary()
    {
        _generation++;
        _library.Clear();
        _listings.Clear();
        _libraryDisks = [.. _disks().Select(disk => (disk, disk.Version))];
        foreach ((WozDisk disk, _) in _libraryDisks)
        {
            // A disk that does not read as a volume has nothing to name code by, and a file that does not read is left
            // out.
            List<(string Name, bool Text, byte[] Data)> files;
            try
            {
                files = Files(SectorDiskReader.Read(disk, proDosOrder: false));
            }
            catch (InvalidDataException)
            {
                continue;
            }

            foreach ((string name, bool text, byte[] data) in files)
            {
                if (text)
                {
                    if (PascalListing.Find(PascalTextFile.Read(data)) is { } listing)
                    {
                        _listings.Add((name, listing));
                    }

                    continue;
                }

                try
                {
                    _library.Add(name, PascalCodeFile.Read(data));
                }
                catch (InvalidDataException)
                {
                    // Not a code file after all.
                }
            }
        }
    }

    // The code and text files on a Pascal or SOS volume, leaving out any file whose blocks cannot be read.
    private static List<(string Name, bool Text, byte[] Data)> Files(byte[] image)
    {
        List<(string Name, bool Text, Func<byte[]> Read)> files = [];
        if (PascalVolume.IsPascalVolume(image, proDosOrder: false))
        {
            PascalVolume volume = PascalVolume.Read(image, proDosOrder: false);
            foreach (PascalFileEntry file in volume.Files.Where(file => file.Kind is PascalFileKind.Code or PascalFileKind.Data or PascalFileKind.Text))
            {
                files.Add(($"{volume.Name}:{file.Name}", file.Kind == PascalFileKind.Text, () => volume.ReadFile(file)));
            }
        }
        else
        {
            SosVolume sos = SosVolume.Read(image, proDosOrder: false);
            foreach (SosFileEntry file in sos.Files.Where(file => file.FileType is 0x02 or 0x03 or 0x05 && file.StorageType is >= 1 and <= 3))
            {
                files.Add(($"/{sos.Name}/{file.Name}", file.FileType == 0x03, () => sos.ReadFile(file.Name)));
            }
        }

        List<(string Name, bool Text, byte[] Data)> read = [];
        foreach ((string name, bool text, Func<byte[]> reader) in files)
        {
            try
            {
                byte[] data = reader();
                if (text || PascalCodeFile.IsCodeFile(data)) { read.Add((name, text, data)); }
            }
            catch (InvalidDataException)
            {
                // A damaged file; the volume's others may still read.
            }
        }

        return read;
    }
}