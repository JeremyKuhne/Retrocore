// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;
using Retrocore.Pascal;

namespace Retrocore.Hosting;

/// <summary>
///  The UCSD p-System's version IV.0 on TI's P-Code card.
/// </summary>
/// <remarks>
///  <para>
///   Where the interpreter keeps the p-machine's state was read from the card's ROM. Its workspace is at
///   <c>&gt;8380</c>, with IPC in R8, MP in R9, SP in R10 and BASE in R14. R13 is the address code is read through and
///   R15 the kind of its memory: zero for the processor's, negative for the video processor's RAM and positive for
///   GROM. The loop that fetches each p-code runs at <c>&gt;8300</c>, where the interpreter copies one of two from the
///   memory expansion when the kind changes: one for code in the processor's memory, one for code read through a port.
///   EREC, CURPROC and the running segment's start are in the memory expansion.
///  </para>
/// </remarks>
internal sealed class Ti99PSystemRuntime : PascalRuntime
{
    private const ushort Fetch = 0x8300;
    private const ushort Workspace = 0x8380;

    // The two fetch loops in the memory expansion, by their first words: INC R8 for code read through a port, and
    // MOVB *R8+,R1 for code in the processor's memory. Both go on with SRL R1,7 and MOV @>2DB2(R1),R2, the table of
    // each p-code's routine.
    private const ushort PortLoop = 0x3250;
    private const ushort MemoryLoop = 0x3298;
    private const ushort PortLoopStart = 0x0588;
    private const ushort MemoryLoopStart = 0xD078;
    private const ushort PortRead = 0xD05D;
    private const ushort Shift = 0x0971;

    // The interpreter's variables.
    private const ushort EnvironmentRecord = 0x2AB4;
    private const ushort CurrentProcedure = 0x2AC2;
    private const ushort SegmentStart = 0x2AE2;

    // An environment record (E_Rec): the segment's global data, the vector of its program's E_Recs, which starts with
    // their number, and its Segment Information Block (SIB).
    private const int GlobalData = 0;
    private const int EnvironmentVector = 2;
    private const int SegmentInformation = 4;

    // A SIB: where the segment is in the processor's memory or the video processor's RAM, or 0, its name, its block and
    // its volume's record, the size of its global data in words, and its machine type, which is not 0 when it has native
    // code, and so runs only from the processor's memory.
    private const int MemoryBase = 0x00;
    private const int VideoBase = 0x02;
    private const int SegmentNameAt = 0x0A;
    private const int SegmentBlock = 0x14;
    private const int VolumeRecord = 0x16;
    private const int DataSize = 0x18;
    private const int MachineType = 0x20;

    // A volume's record starts with its unit. Units 13 to 30 are memory the interpreter runs code from in place: the
    // video processor's RAM, the card's GROMs, and GROMs in the console from >6000.
    private const int VideoUnit = 13;
    private const int CardGromUnit = 14;
    private const int LastGromUnit = 30;
    private const ushort ConsoleGromStart = 0x6000;

    private const ushort CardGromPort = 0x5BFC;
    private const ushort VideoPort = 0x8800;

    private readonly Ti99Machine _machine;
    private readonly PSystemMachine _pSystem;
    private readonly PSystemLibrary _library;
    private PSystemRegisters? _registers;
    private bool _active;

    /// <summary>
    ///  Constructs one.
    /// </summary>
    /// <param name="host">The TMS 9900.</param>
    /// <param name="machine">The machine.</param>
    /// <param name="card">The card.</param>
    internal Ti99PSystemRuntime(IDebugProcessor host, Ti99Machine machine, Ti99PcodeCard card)
        : base(host, "UCSD p-System IV.0", new Ti99PSystemMemory(machine, card))
    {
        _machine = machine;
        _pSystem = new(Memory, Locate);
        _library = new(() => machine.DiskController?.Drives.Select(drive => drive.Disk).OfType<FloppyDisk>() ?? []);
    }

    /// <inheritdoc/>
    public override bool Active => _active;

    /// <inheritdoc/>
    internal override PascalPointer? Mark => _registers?.Mark;

    /// <inheritdoc/>
    internal override IReadOnlyList<(string Name, PascalPointer Pointer)> NamedRegisters => _registers is { } registers
        ?
        [
            ("IPC", registers.Code),
            ("MP", registers.Mark),
            ("SP", registers.Stack),
            ("BASE", registers.Base),
            ("SEG", registers.Segment),
            ("EREC", At(registers.Environment))
        ]
        : [];

    /// <inheritdoc/>
    internal override bool NumbersSegments => false;

    /// <inheritdoc/>
    internal override int Generation => _library.Generation;

    /// <inheritdoc/>
    internal override IReadOnlyList<(string File, PascalListing Listing)> Listings => _library.Listings;

    /// <inheritdoc/>
    internal override bool Refresh() => _library.Refresh();

    /// <inheritdoc/>
    internal override int FirstPcode(string name, PascalListingLine statement) =>
        _library.FirstPcode(name, statement);

    /// <inheritdoc/>
    internal override bool Scan()
    {
        _active = Word(At(PortLoop)) == PortLoopStart
            && Word(At(PortLoop + 2)) == PortRead
            && Word(At(PortLoop + 4)) == Shift
            && Word(At(MemoryLoop)) == MemoryLoopStart
            && Word(At(MemoryLoop + 2)) == Shift;

        if (!_active) { _registers = null; }
        return _active;
    }

    /// <inheritdoc/>
    internal override void Reset() => _registers = null;

    /// <inheritdoc/>
    internal override bool AtFetch(ushort pc) =>
        pc == Fetch
            && _active
            && _machine.Console.Processor.Registers.WorkspacePointer == Workspace
            && Word(At(Fetch)) is PortLoopStart or MemoryLoopStart;

    /// <inheritdoc/>
    internal override PascalFrame? ObserveFetch()
    {
        ushort port = Register(13);
        byte bank = Register(15) == 0 ? Ti99PSystemMemory.Cpu
            : port switch
            {
                VideoPort => Ti99PSystemMemory.Video,
                CardGromPort => Ti99PSystemMemory.CardGrom,
                _ => Ti99PSystemMemory.ConsoleGrom
            };

        _registers = new(
            Word(At(EnvironmentRecord)),
            Word(At(CurrentProcedure)),
            new(Word(At(SegmentStart)), bank),
            new(Register(8), bank),
            At(Register(9)),
            At(Register(10)),
            At(Register(14)));

        return _pSystem.Top(_registers);

        ushort Register(int number) => Word(At(Workspace + (number * 2)));
    }

    /// <inheritdoc/>
    internal override IReadOnlyList<PascalFrame> Frames() =>
        _registers is { } registers ? _pSystem.Frames(registers) : [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each unit has its own, which its environment record names, and a program's are its outer block's locals. A
    ///   segment of a program or unit besides its first has the first's.
    ///  </para>
    /// </remarks>
    internal override PascalFrame? Globals(PascalFrame frame, IReadOnlyList<PascalFrame> frames)
    {
        ushort data = Word(At(frame.Environment + GlobalData));
        if (data == 0) { return null; }
        if (frames.FirstOrDefault(outer => outer.Words != 0 && outer.Mark.Address == data) is { } block)
        {
            return block;
        }

        // The one of the program's segments with the size of this data.
        ushort vector = Word(At(frame.Environment + EnvironmentVector));
        int count = Math.Min((int)Word(At(vector)), byte.MaxValue);
        for (int number = 1; number <= count; number++)
        {
            ushort record = Word(At(vector + (number * 2)));
            if (record == 0 || Word(At(record + GlobalData)) != data) { continue; }
            int words = Word(At(Word(At(record + SegmentInformation)) + DataSize));
            if (words != 0) { return frame with { Procedure = 1, Mark = At(data), Words = words, Locals = words }; }
        }

        return null;
    }

    /// <inheritdoc/>
    internal override string? SegmentName(PascalFrame frame)
    {
        ushort information = Word(At(frame.Environment + SegmentInformation));
        Span<char> name = stackalloc char[8];
        for (int index = 0; index < name.Length; index++)
        {
            char character = (char)Memory.Read((ushort)(information + SegmentNameAt + index), Ti99PSystemMemory.Cpu);
            if (character is < ' ' or > '~') { return null; }
            name[index] = character;
        }

        return name.TrimEnd(' ') is { Length: > 0 } text ? text.ToString() : null;
    }

    /// <inheritdoc/>
    internal override string? Instruction(PascalFrame frame)
    {
        if (!frame.InMemory) { return null; }
        return PSystemPcode.Decode(Read, frame.Offset)?.ToString();

        byte Read(int offset)
        {
            PascalPointer at = frame.Entry.Plus(offset);
            return Memory.Read(at.Address, at.Bank);
        }
    }

    /// <inheritdoc/>
    internal override ushort Word(PascalPointer pointer) => PSystemMachine.Word(Memory, pointer);

    /// <inheritdoc/>
    internal override bool TryGetBank(PascalPointer pointer, out string? bank)
    {
        bank = pointer.Bank == Ti99PSystemMemory.ConsoleGrom ? "grom" : null;
        return pointer.Bank is Ti99PSystemMemory.Cpu or Ti99PSystemMemory.ConsoleGrom;
    }

    /// <inheritdoc/>
    internal override string Format(PascalPointer pointer) => pointer.Bank switch
    {
        Ti99PSystemMemory.Video => $"VDP RAM {pointer}",
        Ti99PSystemMemory.CardGrom => $"P-Code card GROM {pointer}",
        Ti99PSystemMemory.ConsoleGrom => $"GROM {pointer}",
        _ => pointer.ToString()
    };

    private static PascalPointer At(int address) => new((ushort)address, Ti99PSystemMemory.Cpu);

    // Where the segment of an environment record is, as the interpreter finds it at a call or a return.
    private PascalPointer? Locate(ushort environment)
    {
        ushort information = Word(At(environment + SegmentInformation));
        if (Word(At(information + MemoryBase)) is not 0 and ushort memory) { return At(memory); }
        if (Word(At(information + MachineType)) != 0) { return null; }

        int unit = Word(At(Word(At(information + VolumeRecord))));
        if (unit is >= VideoUnit and <= LastGromUnit)
        {
            byte bank = unit switch
            {
                VideoUnit => Ti99PSystemMemory.Video,
                CardGromUnit => Ti99PSystemMemory.CardGrom,
                _ => Ti99PSystemMemory.ConsoleGrom
            };

            // The unit starts with a word for each block, past two, that is where the segment there starts.
            int start = bank == Ti99PSystemMemory.ConsoleGrom ? ConsoleGromStart : 0;
            int entry = start + ((Word(At(information + SegmentBlock)) + 2) * 2);
            return new(Word(new((ushort)entry, bank)), bank);
        }

        return Word(At(information + VideoBase)) is not 0 and ushort video ? new(video, Ti99PSystemMemory.Video) : null;
    }
}
