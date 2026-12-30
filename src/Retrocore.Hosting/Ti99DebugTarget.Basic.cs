// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

// TI BASIC: the BASIC thread, from when TI BASIC starts until the console resets.
//
// The console ROM's EXEC runs the lines: every statement starts at ExecuteProgram::Statement, with ProgramPointer at
// its first token and LinePointer at the text's address in the line number table. The prompt, RUN, errors and the
// program's end are GPL in the GROMs, so those places are GROM addresses, looked at where the GPL interpreter fetches
// an instruction. The program, the variables and the value stack are in VDP RAM.
internal sealed partial class Ti99DebugTarget
{
    // The value stack when it is empty, and the subroutine stack's last address, a byte in the scratchpad.
    private const int ValueStackBase = 0x8324;
    private const int SubroutineStack = 0x8373;

    // SubroutineStack without an address on it.
    private const byte EmptyStack = 0x88;

    // The GPL interpreter's workspace, its R6 there, and the registers PowerUp gives it for the rest of the time.
    private const ushort GplWorkspace = 0x83E0;
    private const int GplAddressRegister = GplWorkspace + (2 * 6);
    private const int GplGromRegister = GplWorkspace + (2 * 13);
    private const int GplVideoRegister = GplWorkspace + (2 * 15);
    private const ushort GromReadData = 0x9800;
    private const ushort VideoWriteAddress = 0x8C02;

    // An item on the value stack; its third byte is its type, here a GOSUB's.
    private const int StackItem = 8;
    private const byte GosubMark = 0x66;

    // What the screen's characters, a message's among them, have more than their codes.
    private const int ScreenOffset = 0x60;

    // GROM addresses from TI BASIC's first on, where nothing is that BASIC runs, stand for its GPL.
    private const ushort ConsoleRomEnd = 0x2000;

    // A place that is none of BasicRom's.
    private const ushort Elsewhere = 0xFFFF;

    // I/O ERROR's operation and error number: FileBlock, and the operation's place in the block.
    private const int FileBlock = 0x8304;
    private const int FileOperation = 4;

    private BasicRom? _basicRom;

    // The other addresses the BASIC thread reads TI BASIC by: the GPL interpreter's GoTo in the console ROM, and in
    // the GROMs the way from a program back to the prompt, a FOR without NEXT, and the messages of that and I/O ERROR.
    private ushort _gplGoTo;
    private ushort _toCommands;
    private ushort _loopIsOpen;
    private ushort _loopMessage;
    private ushort _ioMessage;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only once TI BASIC or a cartridge's Extended BASIC has started: the title screen, the menu and other
    ///   cartridges use the same memory.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => InExtendedBasic
        ? TiExtendedBasicDialect.Instance
        : InTiBasic ? TiBasicDialect.Instance : null;

    /// <inheritdoc/>
    public override BasicRom? BasicRom => InExtendedBasic ? _extendedBasicRom : InTiBasic ? _basicRom : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The sources of the console ROM and of TI BASIC's GROMs, or Extended BASIC's cartridge, before either has
    ///   started.
    ///  </para>
    /// </remarks>
    public override bool HasBasicSource => _basicRom is not null || _extendedBasicRom is not null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The title screen, the menu, and TI BASIC READY.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 20;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TI BASIC is always the menu's first item, and Extended BASIC's cartridge the second, or on the 99/4 the third,
    ///   after Equation Calculator. A file that names neither BASIC runs in the cartridge's; the title screen takes any
    ///   key.
    ///  </para>
    /// </remarks>
    public override char BasicPromptKey(BasicDialect? dialect)
    {
        if (_extendedBasicRom is null || dialect is not (null or TiExtendedBasicDialect)) { return '1'; }
        return _model == Ti99Model.Ti994 ? '3' : '2';
    }

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   VDP RAM below <c>&gt;4000</c>, where TI BASIC keeps the program, and the processor's memory from there, whose
    ///   scratchpad has its pointers.
    ///  </para>
    /// </remarks>
    public override byte BasicPeek(ushort address) => address < Tms9918.VideoMemorySize
        ? _machine.Console.Bus.Video.Memory[address]
        : Peek(address);

    /// <inheritdoc/>
    public override void BasicPoke(ushort address, byte value)
    {
        if (address < Tms9918.VideoMemorySize)
        {
            _machine.Console.Bus.Video.Memory[address] = value;
            return;
        }

        Poke(address, value);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Where the GPL interpreter fetches an instruction of TI BASIC's, its GROM address, which no address of the
    ///   console ROM is.
    ///  </para>
    /// </remarks>
    public override ushort BasicPlace(ushort pc)
    {
        if (InExtendedBasic) { return ExtendedPlace(pc); }
        if (pc >= ConsoleRomEnd) { return Elsewhere; }
        return pc == Stepper.GplFetch && Stepper.GromAddress is >= ConsoleRomEnd and ushort address ? address : pc;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The number before LinePointer's place in the line number table. After the program's last line LinePointer is
    ///   below the table, whose first entry that line is.
    ///  </para>
    /// </remarks>
    public override int BasicCurrentLine
    {
        get
        {
            int place = Word(TiBasicDialect.LinePointer);
            int first = Word(TiBasicDialect.FirstLine) + 2;
            int last = Word(TiBasicDialect.LastLine) - 1;
            return LineAt(Math.Max(first, Math.Min(place, last)) - 2);
        }
    }

    // The number in the line number table, whose high bit is BREAK's mark in Extended BASIC and never set in TI BASIC.
    private int LineAt(int entry) => Word(entry) & 0x7FFF;

    private bool InTiBasic => _basicRom is not null && Stepper.BasicStarted is not 0 && !InExtendedBasic;

    /// <inheritdoc/>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) => InExtendedBasic
        ? ExtendedStatementStart(pc)
        : BasicRom is { } rom && pc == rom.Gone ? (BasicCurrentLine, Word(TiBasicDialect.ProgramPointer)) : null;

    /// <inheritdoc/>
    public override int BasicTextPointer => Word(TiBasicDialect.ProgramPointer) - 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The value stack's top, whose items are GOSUBs, FOR loops and, inside a statement, values.
    ///  </para>
    /// </remarks>
    public override int BasicStack => Word(TiBasicDialect.ValueStack);

    /// <inheritdoc/>
    public override int BasicLiveStack => BasicStack;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A GOSUB's item on the value stack has its line's place in the line number table. As a line has one statement,
    ///   the text pointer is the byte before the line's.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            int bottom = Word(ValueStackBase);
            for (int item = BasicStack; item > bottom && item < Tms9918.VideoMemorySize; item -= StackItem)
            {
                if (BasicPeek((ushort)(item + 2)) != GosubMark) { continue; }
                int place = Word(item);
                gosubs.Add((Word(place - 2), TiBasicDialect.TextAddress(Word(place)) - 1));
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At ShowError, where the message's address in GROM follows the GPL <c>CALL</c>, so it is where the subroutine
    ///   stack's last address points; or at a FOR without NEXT, which RUN finds before the program starts. TI BASIC
    ///   gives errors no codes, but for I/O ERROR's two digits, which are in its message, and a program can't take
    ///   one.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        if (InExtendedBasic) { return ExtendedBasicError(); }
        if (BasicPlace((ushort)ProgramCounter) == _loopIsOpen)
        {
            return (BasicRom.NoLine, Message(_loopMessage), false);
        }

        int message = GromWord(Word(0x8300 | BasicPeek(SubroutineStack)));
        string text = Message(message);
        if (message == _ioMessage) { text = $"{text} {IoErrorDigits()}"; }
        return (-1, text, false);
    }

    private string IoErrorDigits()
    {
        int block = Word(FileBlock) + FileOperation;
        return $"{BasicPeek((ushort)block)}{BasicPeek((ushort)(block + 1)) >> 5}";
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ProgramPointer at the statement and LinePointer at its line, as NextLine leaves them.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        int first = Word(TiBasicDialect.FirstLine);
        int entry = Word(TiBasicDialect.LastLine) + 1 - TiBasicDialect.EntrySize;
        while (entry >= first && LineAt(entry) != line) { entry -= TiBasicDialect.EntrySize; }
        if (entry < first) { throw new InvalidOperationException($"Line {line} is not in the program."); }
        SetWord(TiBasicDialect.LinePointer, entry + 2);
        SetWord(TiBasicDialect.ProgramPointer, textPointer + 1);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the end of a program goes there, without its ** DONE **: the GPL interpreter goes on at ToCommands with
    ///   nothing on its subroutine stack or TI BASIC's value stack, and no program running. Files the program has open
    ///   stay open in their devices. Extended BASIC goes as from an error: one in a subprogram
    ///   leaves its variables to the prompt.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        BasicPoke(SubroutineStack, EmptyStack);
        if (InExtendedBasic)
        {
            // Extended BASIC's functions run in the second bank, and its GPL expects the first.
            _machine.Cartridge?.Write(CartridgeRom, 0);
            SetWord(GplAddressRegister, _extendedToCommands);
        }
        else
        {
            SetWord(TiBasicDialect.ProgramRuns, 0);
            SetWord(TiBasicDialect.ValueStack, Word(ValueStackBase));
            SetWord(GplAddressRegister, _toCommands);
        }

        SetWord(GplGromRegister, GromReadData);
        SetWord(GplVideoRegister, VideoWriteAddress);

        // The VDP takes the next byte of an address as the first, whichever it waited for.
        _ = _machine.Console.Bus.Video.ReadData();
        Tms9900Registers registers = _machine.Console.Processor.Registers;
        registers.WorkspacePointer = GplWorkspace;
        registers.Status = (ushort)(registers.Status & 0xFFF0);
        registers.ProgramCounter = _gplGoTo;
        _machine.Console.Processor.Registers = registers;
        Stepper.Calls.Reset();
        Gpl?.Forget();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The console's ROM, a card's and a cartridge's, but not a cartridge's RAM.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        address < ConsoleRomEnd
            || (address is >= Ti99PeripheralCard.DsrStart and < 0x8000
                && _machine.Cartridge?.IsRam(address) != true);

    // Adds TI BASIC's hooks and its GROMs' source, when the console's ROM and GROMs are the ones the SDK's sources
    // assemble to.
    private void AddBasic(DebugInfo debug, string? directory, AssemblyResult rom)
    {
        string source = Path.Join(Ti99SdkModules.SourceDirectory(directory), Ti99SdkModules.BasicSource);
        if (!SdkFiles.Exists(source)) { return; }
        AssemblyResult basic = Ti99SdkModules.AssembleBasic(source, _model);
        ReadOnlySpan<byte> image = basic.Sections[0].Bytes.Span;
        const int Second = Ti99SdkModules.BasicSecondStart - Ti99SdkModules.BasicStart;
        if (!image[..Ti99SdkModules.GromSize].SequenceEqual(_machine.Console.Bus.Groms[1].Contents)
            || !image[Second..].SequenceEqual(_machine.Console.Bus.Groms[2].Contents))
        {
            return;
        }

        debug.Add(new SourceMapModule(basic, Ti99GromArea.Grom));

        ushort Rom(string name) => (ushort)rom.Symbols[name];
        ushort Grom(string name) => (ushort)basic.Symbols[name];

        // STOP and END share StatementStop; the end of the program comes to End too, and they after it.
        _basicRom = new BasicRom(
            StatementStart: Rom("ExecuteProgram::Statement"),
            Gone: Rom("ExecuteProgram::Statement"),
            Prompt: Grom("ReadCommands::ReadLine"),
            Error: Grom("ShowError"),
            Run: Grom("CommandRun"),
            Continue: Grom("CommandContinue"),
            Stops: new Dictionary<ushort, string>
            {
                [Rom("StatementStop")] = "STOP",
                [Grom("DoService::End")] = "PRGEND",
                [Grom("DoService::ShowBreak")] = BasicRom.Breakpoint,
                [Grom("ScanProgram::LoopIsOpen")] = BasicRom.UnhookedError
            });

        _gplGoTo = Rom("Interpreter::GoTo");
        _toCommands = Grom("DoService::ToCommands");
        _loopIsOpen = Grom("ScanProgram::LoopIsOpen");
        _loopMessage = Grom("MessageForNextError");
        _ioMessage = Grom("MessageIoError");
        Stepper.WatchBasic(Grom("CommandNew"));
    }

    // A message in GROM: its length, then its text as the screen has it.
    private string Message(int address)
    {
        int length = PeekGrom(address);
        char[] text = new char[length];
        for (int index = 0; index < length; index++)
        {
            text[index] = (char)(PeekGrom(address + 1 + index) - ScreenOffset);
        }

        return new string(text);
    }

    private int GromWord(int address) => (PeekGrom(address) << 8) | PeekGrom(address + 1);

    private byte PeekGrom(int address)
    {
        int offset = address % Tmc0430.Space;
        int chip = address / Tmc0430.Space;
        IReadOnlyList<Tmc0430> groms = _machine.Console.Bus.Groms;
        if (chip >= Ti99Roms.ConsoleGroms)
        {
            chip -= Ti99Roms.ConsoleGroms;
            groms = _machine.Cartridge?.Groms ?? [];
        }

        return chip < groms.Count && offset < groms[chip].Contents.Length ? groms[chip].Contents[offset] : (byte)0;
    }

    private int Word(int address) => (BasicPeek((ushort)address) << 8) | BasicPeek((ushort)(address + 1));

    private void SetWord(int address, int value)
    {
        BasicPoke((ushort)address, (byte)(value >> 8));
        BasicPoke((ushort)(address + 1), (byte)value);
    }
}
