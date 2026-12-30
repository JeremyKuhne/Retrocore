// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Coleco;

namespace Retrocore.Hosting;

// SmartBASIC on the Adam: the BASIC thread, while the SmartBASIC that the SDK's source assembles to is in RAM.
//
// SmartBASIC keeps its running state in the Z80's alternate registers: B' holds its flags (bit 0 ONERR is set,
// bit 6 a program is running), C' the bytes left in the statement, and HL' points just past the running line's
// index entry, or is $FFFF for a typed line; DE points into the statement's tokens. Between the short EXX pairs of
// its routines, the alternate set is SmartBASIC's, so that is where its state is read, except where a routine is
// known to have swapped the sets.
internal sealed partial class AdamDebugTarget
{
    // Running a program, in B'.
    private const byte RunningFlag = 0x40;

    // ONERR is set, in B'.
    private const byte OnErrorFlag = 0x01;

    // What EXECUTE_DIRECT keeps of B' (TRACE, NOBREAK, and the two "typed a line" bits), and those two bits: clear the
    // variables and reset the stack before the next typed statement, and CONT cannot go on.
    private const byte DirectKeeps = 0x9C;
    private const byte LineTypedFlags = 0x0C;

    // RESET_STACK's stack: STACK_BOTTOM's address in its last word.
    private const ushort StackTop = 0xD380;

    // How far the stack is searched for the return address that says what SmartBASIC is doing.
    private const int MaximumStackSearch = 0x400;

    // A CALL's length: what the return address it pushes is past it by.
    private const int CallSize = 3;

    // GOSUB frames followed, at most.
    private const int MaximumGosubs = 256;

    // The bytes compared to say SmartBASIC is in memory, from EXECUTE_STATEMENT.
    private const int SignatureLength = 16;

    // The first error ONERR can't take: Break, from STOP ($14). The Break key's error ($13), which prints Break too.
    // Can't Continue ($15), which CONT reports past REPORT_TRAPPABLE_ERROR.
    private const byte StopError = 0x14;
    private const byte BreakKeyError = 0x13;
    private const byte CantContinueError = 0x15;

    // The first of the DOS errors, which REPORT_DOS_ERROR reports and ONERR can take: their messages are
    // DOS_ERROR_MESSAGES's, printed as they are.
    private const byte FirstDosError = 0x16;

    // HL' for a typed line, which has no index entry.
    private const ushort DirectLine = 0xFFFF;

    private BasicRom? _smartBasicRom;
    private byte[] _signature = [];
    // The other addresses the BASIC thread reads SmartBASIC by.
    private ushort _commandLoop;
    private ushort _warmStart;
    private ushort _executeNext;
    private ushort _endOfProgram;
    private ushort _cantContinue;
    private ushort _gosubFrame;
    private ushort _errorCodes;
    private ushort _errorMessages;
    private ushort _dosErrorMessages;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only while SmartBASIC is in memory: EOS loads it from a Data Pack or disk, and other programs use the same
    ///   memory.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => SmartBasicActive ? SmartBasicDialect.Instance : null;

    /// <inheritdoc/>
    public override BasicRom? BasicRom => SmartBasicActive ? _smartBasicRom : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SmartBASIC's source, before EOS has loaded it.
    ///  </para>
    /// </remarks>
    public override bool HasBasicSource => _smartBasicRom is not null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   EOS boots the pack in the first Data Pack drive, which must hold SmartBASIC, and reads its 28K.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 200;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   EOS starts SmartBASIC from the pack itself.
    ///  </para>
    /// </remarks>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A typed line is direct, HL' $FFFF, even where a GOSUB in it has set B''s running bit; and so is the prompt
    ///   after a program has ended, which leaves that bit set until the next typed line: COMMAND_LOOP's start, or the
    ///   nearer of the command loop's return addresses and the statement handlers' on the stack, says which.
    ///  </para>
    /// </remarks>
    public override bool BasicInDirectMode
    {
        get
        {
            (byte flags, ushort line) = Interpreter();
            if ((flags & RunningFlag) == 0 || line == DirectLine) { return true; }
            Z80Registers registers = _machine.Processor.Registers;
            if (registers.PC == _commandLoop) { return true; }
            for (int at = registers.SP; at < StackTop && at < registers.SP + MaximumStackSearch; at += 2)
            {
                // COMMAND_LOOP's address, which it pushes while it reads and stores a line (and pops before running a
                // typed one), or PRINT_PROMPT's return address.
                int word = Word(at);
                if (word == _commandLoop || word == _commandLoop + CallSize) { return true; }
                if (word == _executeNext) { return false; }
            }

            return false;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The number in the line's index entry, which HL' points just past; $FFFF for a typed line.
    ///  </para>
    /// </remarks>
    public override int BasicCurrentLine
    {
        get
        {
            (_, ushort line) = Interpreter();
            return line == DirectLine ? DirectLine : Word(line - SmartBasicDialect.IndexEntrySize);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every statement starts at EXECUTE_STATEMENT, with DE at its length byte, where each line's statements begin
    ///   (<see cref="SmartBasicDialect.StatementOffsets"/>).
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) =>
        _smartBasicRom is { } rom && pc == rom.Gone ? (BasicCurrentLine, _machine.Processor.Registers.DE) : null;

    /// <inheritdoc/>
    public override int BasicTextPointer => _machine.Processor.Registers.DE - 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   IY, the newest FOR loop's frame, or RESET_STACK's $D37E when no loop is running; GOSUB's frames are IX's
    ///   (<see cref="BasicGosubs"/>).
    ///  </para>
    /// </remarks>
    public override int BasicStack => _machine.Processor.Registers.IY;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   IY, as <see cref="BasicStack"/>.
    ///  </para>
    /// </remarks>
    public override int BasicLiveStack => _machine.Processor.Registers.IY;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From IX, which points at the newest GOSUB's frame (GOSUB_FRAME's address, the token pointer, HL', then the
    ///   IX and IY before it), or at RESET_STACK's bottom. A GOSUB typed at the prompt returns to line $FFFF. The text
    ///   pointer is the byte before the GOSUB's last, so the place after it is still the GOSUB's statement.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            int frame = _machine.Processor.Registers.IX;
            for (int count = 0; count < MaximumGosubs && frame < StackTop && Word(frame) == _gosubFrame; count++)
            {
                int line = Word(frame + 4);
                int number = line == DirectLine ? DirectLine : Word(line - SmartBasicDialect.IndexEntrySize);

                // The frame's DE is on the GOSUB's last byte, and the next statement's length byte follows it.
                gosubs.Add((number, Word(frame + 2) - 1));
                frame = Word(frame + 6);
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At REPORT_TRAPPABLE_ERROR, with A the error: its code is the one ERROR_CODES gives a program (Break's is
    ///   255), its message is what SmartBASIC prints, and ONERR takes it when set. The Break key's error is one ONERR
    ///   can take, so it stops here as an error rather than as the program's end. At CANT_CONTINUE_ALTERNATE, where a
    ///   program's CONT goes before A is loaded, the error is Can't Continue, which ONERR never takes. At
    ///   REPORT_DOS_ERROR, A is a DOS error ($16 on), printed without SmartBASIC's ? and " Error", which ONERR takes
    ///   in a running program.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        Z80Registers registers = _machine.Processor.Registers;
        byte error = registers.PC == _cantContinue ? CantContinueError : registers.A;
        int code = BasicPeek((ushort)(_errorCodes + error));
        (byte flags, _) = Interpreter();
        if (error >= FirstDosError)
        {
            bool taken = (flags & (RunningFlag | OnErrorFlag)) == (RunningFlag | OnErrorFlag);
            return (code, CountedText(_dosErrorMessages, error - FirstDosError), taken);
        }

        string message = CountedText(_errorMessages, error == BreakKeyError ? StopError : error);
        bool handled = error < StopError && (flags & OnErrorFlag) != 0;
        return (code, error < StopError && error != BreakKeyError ? $"?{message} Error" : $"?{message}", handled);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As NEXT_STATEMENT leaves it for EXECUTE_STATEMENT: DE at the statement's length byte, C' its length, and HL'
    ///   just past the line's index entry.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        int entry = IndexEntry(line) ?? throw new InvalidOperationException($"Line {line} is not in the program.");
        Z80Registers registers = _machine.Processor.Registers;
        ushort statement = (ushort)(textPointer + 1);
        registers.DE = statement;
        registers.AlternateHL = (ushort)(entry + SmartBasicDialect.IndexEntrySize);
        registers.AlternateBC = (ushort)((registers.AlternateBC & 0xFF00) | BasicPeek(statement) | (RunningFlag << 8));
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As a typed line leaves SmartBASIC: WARM_START resets the stack, B' keeps what EXECUTE_DIRECT keeps, with the
    ///   bits STORE_LINE sets, so the next typed statement clears the variables and CONT cannot go on, and HL' is a
    ///   typed line's.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        Z80Registers registers = _machine.Processor.Registers;
        byte flags = (byte)((registers.AlternateBC >> 8) & DirectKeeps | LineTypedFlags);
        registers.AlternateBC = (ushort)((flags << 8) | (registers.AlternateBC & 0xFF));
        registers.AlternateHL = 0xFFFF;
        registers.SP = StackTop;
        registers.PC = _warmStart;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SmartBASIC, while it is in memory, and EOS: what a BASIC step into machine code steps over.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        SmartBasicActive
            && (address - (uint)ColecoSdkModules.SmartBasicOrigin < ColecoSdkModules.SmartBasicSize
                || address >= ColecoSdkModules.EosOrigin);

    // Whether SmartBASIC is in RAM: EXECUTE_STATEMENT's bytes are its own.
    private bool SmartBasicActive
    {
        get
        {
            if (_smartBasicRom is not { } rom || _signature.Length == 0) { return false; }
            if (_machine.Bus.AreaAt(rom.Gone) != AdamMemoryArea.Ram) { return false; }
            for (int index = 0; index < _signature.Length; index++)
            {
                if (_machine.Bus.Peek((ushort)(rom.Gone + index)) != _signature[index]) { return false; }
            }

            return true;
        }
    }

    // SmartBASIC's flags and line pointer: the alternate B and HL, or the main ones where END_OF_PROGRAM and
    // CANT_CONTINUE_ALTERNATE have the sets swapped.
    private (byte Flags, ushort Line) Interpreter()
    {
        Z80Registers registers = _machine.Processor.Registers;
        return registers.PC == _endOfProgram || registers.PC == _cantContinue
            ? (registers.B, registers.HL)
            : ((byte)(registers.AlternateBC >> 8), registers.AlternateHL);
    }

    // The text at an index in a table of counted texts, as ERROR_MESSAGES and DOS_ERROR_MESSAGES are.
    private string CountedText(int table, int index)
    {
        int at = table;
        for (int skip = 0; skip < index; skip++) { at += BasicPeek((ushort)at) + 1; }
        int length = BasicPeek((ushort)at);
        char[] text = new char[length];
        for (int character = 0; character < length; character++)
        {
            text[character] = (char)BasicPeek((ushort)(at + 1 + character));
        }

        return new string(text);
    }

    // The address of a line's index entry, or null when the program has no such line.
    private int? IndexEntry(int line)
    {
        int index = Word(SmartBasicDialect.LineIndex);
        int count = Word(SmartBasicDialect.LineCount);
        for (int number = 0; number < count; number++)
        {
            int entry = index + (number * SmartBasicDialect.IndexEntrySize);
            if (Word(entry) == line) { return entry; }
        }

        return null;
    }

    // Adds SmartBASIC's source, active wherever memory holds its bytes, and its BASIC hooks.
    private void AddSmartBasic(DebugInfo debug, string? directory)
    {
        string source = Path.Join(ColecoSdkModules.SourceDirectory(directory), ColecoSdkModules.SmartBasicSource);
        if (!SdkFiles.Exists(source)) { return; }
        AssemblyResult result = ColecoSdkModules.AssembleSmartBasic(source);
        debug.Add(new SourceMapModule(result, area: null));
        IReadOnlyDictionary<string, long> symbols = result.SymbolsWithHistoricalNames;
        ushort Symbol(string name) => (ushort)symbols[name];

        // STOP reports Break through PRINT_ERROR; END and running off the last line both reach END_OF_PROGRAM. A
        // program's CONT reports Can't Continue past REPORT_TRAPPABLE_ERROR, from CANT_CONTINUE_ALTERNATE. A typed
        // CONT is direct, so the stop there passes it by. REPORT_DOS_ERROR reports the DOS errors, which never reach
        // REPORT_ERROR.
        _smartBasicRom = new BasicRom(
            StatementStart: Symbol("EXECUTE_STATEMENT"),
            Gone: Symbol("EXECUTE_STATEMENT"),
            Prompt: Symbol("COMMAND_LOOP"),
            Error: Symbol("REPORT_TRAPPABLE_ERROR"),
            Run: Symbol("STMT_RUN"),
            Continue: Symbol("STMT_CONT"),
            Stops: new Dictionary<ushort, string>
            {
                [Symbol("STMT_STOP")] = "STOP",
                [Symbol("STMT_END")] = "END",
                [Symbol("END_OF_PROGRAM")] = "PRGEND",
                [Symbol("CANT_CONTINUE_ALTERNATE")] = BasicRom.UnhookedError,
                [Symbol("REPORT_DOS_ERROR")] = BasicRom.UnhookedError
            });

        _commandLoop = Symbol("COMMAND_LOOP");
        _warmStart = Symbol("WARM_START");
        _executeNext = Symbol("EXECUTE_NEXT");
        _endOfProgram = Symbol("END_OF_PROGRAM");
        _cantContinue = Symbol("CANT_CONTINUE_ALTERNATE");
        _gosubFrame = Symbol("GOSUB_FRAME");
        _errorCodes = Symbol("ERROR_CODES");
        _errorMessages = Symbol("ERROR_MESSAGES");
        _dosErrorMessages = Symbol("DOS_ERROR_MESSAGES");

        int offset = _smartBasicRom.Gone - ColecoSdkModules.SmartBasicOrigin;
        _signature = result.Sections[0].Bytes.Slice(offset, SignatureLength).ToArray();
    }

    private int Word(int address) => BasicPeek((ushort)address) | (BasicPeek((ushort)(address + 1)) << 8);
}
