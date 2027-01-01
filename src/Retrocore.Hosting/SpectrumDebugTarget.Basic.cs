// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Hosting;

// Spectrum BASIC: the BASIC thread, for the 16K's and 48K's ROM. Its routines are found by address, so that a dump needs
// no source; the names are the SDK source's. A 128's BASIC has an interpreter of its own in its other ROM.
internal sealed partial class SpectrumDebugTarget
{
    // NextStatement::RunOne, and the instruction in it that comes after its tests for a line's end and an empty
    // statement: HL and TextPointer have the statement's first character, and A is that character.
    private const ushort RunOne = 0x1B29;
    private const ushort StatementFound = 0x1B3D;

    // The main loop's code, from MainLoop through Report to StoreLine; and where errors go in the editor, and while it
    // shows the line.
    private const ushort MainLoop = 0x12A2;
    private const ushort MainLoopEnd = 0x15AF;
    private const ushort EditError = 0x107F;
    private const ushort EditFull = 0x1167;

    // WaitForKey::Again, where the editor waits for a key, and the seconds that a write waits for BASIC to come there.
    private const ushort KeyLoop = 0x15DE;
    private const int LongestCommand = 5;

    // MainLoop::EditAgain; Report, which is also the address errors return to; ReportErrorInL; and the handlers of RUN and
    // CONTINUE.
    private const ushort EditAgain = 0x12AC;
    private const ushort Report = 0x1303;
    private const ushort ReportErrorInL = 0x0055;
    private const ushort RunStatement = 0x1EA1;
    private const ushort ContinueProgram = 0x1E5F;

    // Where STOP's and BREAK's reports are shown to be, so that they aren't errors: in the middle of an instruction, where
    // the Z80 never is. The program's end, and STOP at INPUT before its report, are at the address after.
    private const ushort Stopping = ReportErrorInL + 1;
    private const ushort Ending = ReportErrorInL + 2;

    // And where STOP typed at INPUT is, in another instruction's middle.
    private const ushort StoppingInput = RunOne + 1;

    // The system variables, by the source's names.
    private const ushort ErrorNumber = 0x5C3A;
    private const ushort Flags = 0x5C3B;
    private const ushort ErrorStack = SpectrumBasicDialect.ErrorStack;
    private const ushort NewStatement = 0x5C44;
    private const ushort LineNumber = SpectrumBasicDialect.CurrentLine;
    private const ushort StatementNumber = 0x5C47;
    private const ushort NextLine = 0x5C55;
    private const ushort TextPointer = 0x5C5D;
    private const ushort AssignmentFlags = 0x5C71;

    // Flags: BASIC runs, rather than checks a line; and AssignmentFlags: INPUT edits, rather than the main loop.
    private const byte Running = 0x80;
    private const byte InputMode = 0x20;

    // In FLAGS: the cursor is L, not K.
    private const byte LetterMode = 0x08;

    // What the machine's stack has at its base, where a GO SUB would have its line's high byte, and a GO SUB's bytes.
    private const byte GosubEnd = 0x3E;
    private const int GosubEntrySize = 3;
    private const int MaximumGosubs = 256;

    // How deep INPUT and the editor put their own addresses for errors.
    private const int MaximumHandlers = 4;

    // ErrorNumber's codes, one less than the reports' numbers, that aren't errors.
    private const byte StopCode = 0x08;
    private const byte TapeBreakCode = 0x0C;
    private const byte InputStopCode = 0x10;
    private const byte BreakCode = 0x14;
    private const byte OkCode = 0xFF;

    private static readonly string[] s_errors =
    [
        "1 NEXT without FOR", "2 Variable not found", "3 Subscript wrong", "4 Out of memory", "5 Out of screen",
        "6 Number too big", "7 RETURN without GOSUB", "8 End of file", "9 STOP statement", "A Invalid argument",
        "B Integer out of range", "C Nonsense in BASIC", "D BREAK - CONT repeats", "E Out of DATA", "F Invalid file name",
        "G No room for line", "H STOP in INPUT", "I FOR without NEXT", "J Invalid I/O device", "K Invalid colour",
        "L BREAK into program", "M RAMTOP no good", "N Statement lost", "O Invalid stream", "P FN without DEF",
        "Q Parameter error", "R Tape loading error"
    ];

    private static readonly BasicRom s_basicRom = new(
        RunOne,
        Gone: StatementFound,
        Prompt: EditAgain,
        Error: ReportErrorInL,
        Run: RunStatement,
        Continue: ContinueProgram,
        new Dictionary<ushort, string>
        {
            [Stopping] = BasicRom.StopOrBreak,
            [StoppingInput] = BasicRom.StopInInput,
            [Report] = "ENDCON"
        });

    private bool? _basicKnown;

    /// <inheritdoc/>
    public override bool HostsBasic => !_machine.Bus.Is128;

    /// <inheritdoc/>
    public override BasicDialect? Basic => HostsBasic ? BasicDialect.Spectrum : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Null when the machine's ROM isn't Sinclair's, or has another statement loop.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom =>
        HostsBasic && (_basicKnown ??= Known(address => _machine.Bus.Rom[address])) ? s_basicRom : null;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A cartridge takes the ROM's place. The ZX Interface 1's ROM is a part of BASIC.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => InInterface1 || Known(address => Peek(address));

    /// <inheritdoc/>
    public override double BasicBootSeconds => 10;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line that was typed runs as number -2, but the last line of a program stays the current one when the program
    ///   ends. The main loop is running then: it is in its own code with its stack where the errors' address was, or
    ///   has the editor's return there or one to itself, but not for INPUT. <c>RUNNING</c> doesn't tell, as VAL turns it off for its own check, nor
    ///   does another address there, as a program can move ERR_SP so that BREAK doesn't stop it.
    ///  </para>
    /// </remarks>
    public override bool BasicInDirectMode
    {
        get
        {
            if (BasicDialect.Spectrum.InDirectMode(BasicMemory)) { return true; }
            bool input = (Peek(AssignmentFlags) & InputMode) != 0;
            Z80Registers registers = _machine.Processor.Registers;
            int handler = Word(ErrorStack);
            return registers.PC != Report
                && ((registers.SP == handler + 2 && IsMainLoop(registers.PC))
                    || (!input && (Word(handler) is EditError or EditFull || IsMainLoop(Word(handler)))));

            static bool IsMainLoop(int address) => address is >= MainLoop and < MainLoopEnd and not Report;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One before the statement's first character.
    ///  </para>
    /// </remarks>
    public override int BasicTextPointer => Word(TextPointer) - 1;

    /// <inheritdoc/>
    public override int BasicStack => Word(ErrorStack);

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The same loop checks a line that has been typed, before any of it runs.
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) =>
        pc == StatementFound && BasicRom is not null && !InInterface1 && (Peek(Flags) & Running) != 0
            ? (BasicCurrentLine, BasicTextPointer + 1)
            : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A report comes to the same place whether it is an error's or not. The cursor key that stands for STOP at INPUT
    ///   LINE goes to the report without it, so STOP at any INPUT is taken at the report.
    ///  </para>
    /// </remarks>
    public override ushort BasicPlace(ushort pc)
    {
        if (InInterface1) { return Interface1Place(pc); }
        return pc switch
        {
            ReportErrorInL => ErrorPlace(_machine.Processor.Registers.L),
            Report when Peek(ErrorNumber) == InputStopCode => StoppingInput,
            _ => pc
        };
    }

    // The place that stands for an error's code.
    private static ushort ErrorPlace(byte code) => code switch
    {
        StopCode or TapeBreakCode or BreakCode => Stopping,
        InputStopCode or OkCode => Ending,
        _ => ReportErrorInL
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   They are above the errors' address: the line, and the number of the statement to return to, which is the one
    ///   after the GO SUB. One that was typed isn't in the program.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            if (ProgramHandler() is not { } handler) { return gosubs; }
            int at = handler + 2;
            for (int count = 0; count < MaximumGosubs && Peek((ushort)(at + 1)) != GosubEnd; count++)
            {
                int line = Word(at);
                int statement = Peek((ushort)(at + 2)) - 2;
                at += GosubEntrySize;
                if (SpectrumBasicDialect.Instance.FindLine(BasicMemory, line) is not { } found) { continue; }
                List<int> starts = SpectrumBasicDialect.Instance.StatementStarts(found.Text);
                gosubs.Add((line, found.Address + starts[Math.Clamp(statement, 0, starts.Count - 1)] - 1));
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An error in what is typed for INPUT, or in the editor, goes to a handler of its own.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        if (InInterface1 && ProgramCounter == Interface1Report)
        {
            return (-1, Interface1Error(), (Peek(Interface1Flags) & TakesErrors) != 0);
        }

        bool handled = Word(Word(ErrorStack)) != Report;
        int code = InInterface1 ? Peek(ErrorNumber) : _machine.Processor.Registers.L;
        return (-1, code < s_errors.Length ? s_errors[code] : $"error {code}", handled);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM starts a line: the statement's number is what GO SUB and CONTINUE come back to.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        (int start, byte[] text) = SpectrumBasicDialect.Instance.FindLine(BasicMemory, line)
            ?? throw new ArgumentException($"There is no line {line}.");

        int address = textPointer + 1;
        if (Peek((ushort)address) is (byte)':' or SinclairBasicDialect.Enter)
        {
            throw new ArgumentException($"Line {line} has no statement there, so BASIC goes past it.");
        }

        LeaveInterface1();
        int statement = SpectrumBasicDialect.Instance.StatementStarts(text).FindLastIndex(offset => start + offset <= address);
        SetWord(LineNumber, line);
        SetWord(NextLine, start + text.Length + 1);
        SetWord(TextPointer, address);
        Poke(StatementNumber, (byte)(statement + 1));
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            HL = (ushort)address,
            A = Peek((ushort)address)
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack as CLEAR leaves it, without any GO SUB, and no jump, error or INPUT on its way.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        LeaveInterface1();
        int top = Word(SpectrumBasicDialect.LastRamByte);
        Poke((ushort)top, GosubEnd);
        SetWord(ErrorStack, top - 3);
        SetWord(top - 3, Report);
        Poke(NewStatement, 0xFF);
        Poke(ErrorNumber, OkCode);

        // As after a report, the first key typed is a keyword's.
        Poke(Flags, (byte)(Peek(Flags) & ~(Running | LetterMode)));
        Poke(AssignmentFlags, 0);
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            SP = (ushort)(top - 1),
            IY = ErrorNumber,
            PC = rom.Prompt,
            Iff1 = true,
            Iff2 = true
        };

        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At the prompt BASIC first comes to wait for a key. Before that the main loop still empties the line to edit, at
    ///   an address it has in a register, where the new program would be by then. A running program is at a statement, or
    ///   in the ROM, as at INPUT, and the caller sends BASIC to its prompt.
    ///  </para>
    /// </remarks>
    public override void WriteBasicProgram(BasicProgram program)
    {
        if (BasicRom is { } rom && BasicInDirectMode && !WaitForEditor(rom))
        {
            throw new InvalidOperationException("BASIC is busy with a command. Wait until it ends, or stop it.");
        }

        base.WriteBasicProgram(program);
    }

    /// <inheritdoc/>
    public override bool InRom(uint address) => _machine.Bus.AreaAt((ushort)address) != SpectrumMemoryArea.Ram;

    // Runs until the editor waits for a key of a line, and not of an answer to INPUT. Returns whether it came to that.
    // A program that a typed RUN starts meanwhile is stopped at its first statement.
    private bool WaitForEditor(BasicRom rom)
    {
        ulong end = MachineTicks + (ulong)(MachineHertz * LongestCommand);
        while (true)
        {
            if (Processor.IsInstructionBoundary)
            {
                bool isEditing = _machine.Processor.Registers.PC == KeyLoop
                    && !InInterface1
                    && Word(Word(ErrorStack)) == EditError
                    && (Peek(AssignmentFlags) & InputMode) == 0;

                if (isEditing || MachineTicks >= end) { return isEditing; }
                bool isProgram = _machine.Processor.Registers.PC == rom.StatementStart
                    && !InInterface1
                    && (Peek(Flags) & Running) != 0
                    && !BasicDialect.Spectrum.InDirectMode(BasicMemory);

                if (isProgram) { EnterBasicPrompt(rom); }
            }

            Processor.StepCycle();
        }
    }

    // Where the address that a program's errors go to is on the stack: ErrorStack's, or while INPUT edits, the one that the
    // editor and INPUT have kept above their own.
    private int? ProgramHandler()
    {
        int at = Word(ErrorStack);
        for (int count = 0; count < MaximumHandlers; count++)
        {
            if (Word(at) == Report) { return at; }
            at = Word(at + 2);
        }

        return null;
    }

    // Whether the ROM's statement loop is in memory: RunOne's CALL and INC, and the hook's LD HL,StatementDone and PUSH;
    // and the errors' LD [IY],L.
    private static bool Known(Func<ushort, byte> read) =>
        Has(read, RunOne, [0xCD, 0xBF, 0x16, 0xFD, 0x34, 0x0D])
            && Has(read, StatementFound, [0x21, 0x76, 0x1B, 0xE5])
            && Has(read, ReportErrorInL, [0xFD, 0x75, 0x00]);

    private static bool Has(Func<ushort, byte> read, ushort address, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (read((ushort)(address + index)) != bytes[index]) { return false; }
        }

        return true;
    }

    private int Word(int address) => Peek((ushort)address) | (Peek((ushort)(address + 1)) << 8);

    private void SetWord(int address, int value)
    {
        Poke((ushort)address, (byte)value);
        Poke((ushort)(address + 1), (byte)(value >> 8));
    }
}
