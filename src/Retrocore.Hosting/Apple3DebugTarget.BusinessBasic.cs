// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Touki.Text;

namespace Retrocore.Hosting;

internal sealed partial class Apple3DebugTarget
{
    // How many of ExecuteStatement's (Apple's GONE's) bytes say Business BASIC is in memory.
    private const int BusinessGoneLength = 8;

    // Business BASIC's zero page, at $1A00 while it runs, and its stack, in the page after.
    private const ushort CurrentLineAddress = BusinessBasicDialect.ZeroPage + 0x4B;
    private const ushort TextPointerAddress = BusinessBasicDialect.ZeroPage + 0xBC;
    private const ushort ErrorFlagAddress = BusinessBasicDialect.ZeroPage + 0x96;
    private const ushort StatementStackAddress = BusinessBasicDialect.ZeroPage + 0x97;
    private const int BasicStackPage = BusinessBasicDialect.ZeroPage + 0x100;

    // The stack entries' tokens and sizes: FOR's 20 bytes, and GOSUB's six. In 1.0, whose GOSUB leaves the entry on top
    // of the statement's return address, that makes eight.
    private const byte ForToken = 0x81;
    private const byte GosubToken = 0xBE;
    private const int ForSize = 20;
    private const int GosubSize = 6;
    private const int GosubSize10 = 8;
    private const int Version10 = 100;
    private const byte OnErrActive = 0x80;

    // TEMPPT and the first of the string temporaries, TEMPST; and SUBFLG.
    private const ushort TemporaryPointerAddress = BusinessBasicDialect.ZeroPage + 0x26;
    private const byte FirstTemporary = 0x29;
    private const ushort SubscriptFlagAddress = BusinessBasicDialect.ZeroPage + 0x0A;

    // The start of SOS's kernel in the system bank.
    private const int SosKernelStart = 0xB800;
    private const int Sos10KernelStart = 0xC000;

    // The end of the switchable banks' window.
    private const int SwitchableEnd = 0xA000;

    // The versions of Business BASIC the SDK's source builds and Apple's disks have, 1.23, 1.0, 1.1, 1.2 and 1.3. They
    // share the parts of the zero page used here. The version last in memory is first, 1.23 until one is, as its module
    // is among the session's. The array is replaced, not changed: the session reads it while the machine runs.
    private BusinessInterpreter[] _businessInterpreters = [];

    // The version in memory, if any.
    private BusinessInterpreter? ActiveBusiness
    {
        get
        {
            foreach (BusinessInterpreter interpreter in _businessInterpreters)
            {
                if (InBasicBank(interpreter)) { return interpreter; }
            }

            return null;
        }
    }

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Business BASIC 1.23, 1.0, 1.1, 1.2 or 1.3, while its interpreter is in memory where SOS loads it: at
    ///   <c>$5200</c>, <c>$5F00</c>, <c>$5500</c>, <c>$5400</c> or <c>$5000</c> in the bank it recorded at its start.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => ActiveBusiness is not null ? BasicDialect.BusinessBasic : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>BGRAF.INV</c>'s <c>PERFORM GRAFIXMODE</c> moves the program up to make room for the graphics it draws, and
    ///   <c>PERFORM RELEASE</c> moves it back.
    ///  </para>
    /// </remarks>
    public override bool BasicProgramMoves => true;

    /// <inheritdoc/>
    public override BasicRom? BasicRom => ActiveBusiness?.Rom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Business BASIC's source, before SOS has loaded it from the disk.
    ///  </para>
    /// </remarks>
    public override bool HasBasicSource => _businessInterpreters.Length != 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SOS boots from the disk, loads BASIC, and BASIC runs the disk's HELLO before its prompt.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 120;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A key would reach the disk's HELLO, which may have ON KBD.
    ///  </para>
    /// </remarks>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As BASIC's error handler does on its way to MAIN: the string temporaries are freed, subscripts allowed,
    ///   ON ERR turned off, direct mode marked, and the stack emptied but for the zero at its bottom, which FNDFOR
    ///   stops at.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        Poke(TemporaryPointerAddress, FirstTemporary);
        Poke(SubscriptFlagAddress, 0);
        Poke(CurrentLineAddress + 1, 0xFF);
        Poke(ErrorFlagAddress, 0);
        byte empty = ActiveBusiness?.EmptyStack ?? 0xFE;
        Poke((uint)(BasicStackPage + empty + 1), 0);
        ProcessorRegisters registers = _machine.Processor.Registers;
        registers.StackPointer = empty;
        registers.ProgramCounter = rom.Prompt;
        _machine.Processor.Registers = registers;
        _calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TXTPTR with its X-byte, as a flat address (<see cref="BusinessBasicDialect.Flat(byte, int)"/>).
    ///  </para>
    /// </remarks>
    public override int BasicTextPointer => FlatPointer(TextPointerAddress);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each statement starts at ExecuteStatement (Apple's GONE), with TextPointer before its first byte.
    ///   ExecuteStatement also runs for an empty statement, a colon followed by another or by the line's end, and goes
    ///   straight back to NextStatement without running anything; that is no statement.
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc)
    {
        if (BasicRom is not { } rom || pc != rom.Gone) { return null; }
        int address = BasicTextPointer + 1;
        (byte xByte, int at) = BusinessBasicDialect.Split(address);
        byte first = ReadFar(xByte, (ushort)at);
        return first is (byte)':' or 0 ? null : (Peek(CurrentLineAddress) | (Peek(CurrentLineAddress + 1) << 8), address);
    }

    /// <inheritdoc/>
    public override int BasicStack => BasicStackPage + Peek(StatementStackAddress) + 1;

    /// <inheritdoc/>
    public override int BasicLiveStack => BasicStackPage + _machine.Processor.Registers.StackPointer + 1;

    /// <inheritdoc/>
    public override int BasicForSize => ForSize;

    /// <inheritdoc/>
    public override int BasicGosubSize => ActiveBusiness?.GosubSize ?? GosubSize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each GOSUB entry holds the line it was in and its text pointer as an offset from ProgramStart: a bank, which
    ///   may be negative, and a 16-bit offset. The pointer is at the colon or zero after the GOSUB, where RETURN goes
    ///   on from; in 1.0 it is at the line number, and RETURN skips the statement. The address given is the byte before
    ///   it, in the GOSUB statement.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> entries = [];
            int start = FlatPointer(BusinessBasicDialect.ZeroPage + 0x39);
            int size = BasicGosubSize;
            for (int at = StackTop; at <= BasicStackPage + 0x100 - size;)
            {
                byte token = Peek((ushort)at);
                if (token == ForToken)
                {
                    at += ForSize;
                }
                else if (token == GosubToken)
                {
                    int line = Peek((ushort)(at + 1)) | (Peek((ushort)(at + 2)) << 8);
                    int bank = (sbyte)Peek((ushort)(at + 3));
                    int offset = (Peek((ushort)(at + 4)) << 8) | Peek((ushort)(at + 5));
                    entries.Add((line, start + (bank * 0x8000) + offset - 1));
                    at += size;
                }
                else
                {
                    break;
                }
            }

            return entries;
        }
    }

    // BASIC's most recent stack entry. At ExecuteStatement, before it saves the stack pointer in StatementStack, the
    // stack pointer itself: RETURN goes on at NextStatement::SavePlace, past NextStatement's save, so StatementStack
    // still holds the subroutine's depth there.
    private int StackTop => BasicRom is { } rom && _machine.Processor.Registers.ProgramCounter == rom.Gone
        ? BasicLiveStack
        : BasicStack;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At ReportError, X is the error's place in ErrorMessages, from 1; the message is read from there.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.X;
        string message = ErrorMessage(code) is { } text ? $"?{text} ERROR" : $"error {code}";
        return (code, message, (Peek(ErrorFlagAddress) & OnErrActive) != 0);
    }

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        (byte xByte, int address) = BusinessBasicDialect.Split(textPointer);
        Poke(CurrentLineAddress, (byte)line);
        Poke(CurrentLineAddress + 1, (byte)(line >> 8));
        Poke(TextPointerAddress, (byte)address);
        Poke(TextPointerAddress + 1, (byte)(address >> 8));
        Poke(TextPointerAddress - BusinessBasicDialect.XByteOffset, xByte);
    }

    // Whether a version's interpreter is in memory: ExecuteStatement's bytes are where its source puts them, in the
    // bank BASIC recorded at its start. That bank is not always the one the window shows: SOS shows its drivers' banks
    // while they run, as the console's does while BASIC waits for a key.
    private bool InBasicBank(BusinessInterpreter interpreter)
    {
        byte bank = Peek((ushort)interpreter.Bank);
        ReadOnlySpan<byte> gone = interpreter.Gone;
        for (int index = 0; index < gone.Length; index++)
        {
            if (_machine.Bus.PeekBank(bank, (ushort)(interpreter.Rom.Gone + index)) != gone[index]) { return false; }
        }

        return true;
    }

    // Whether the bank in the $2000-$9FFF window now is BASIC's: ExecuteStatement's bytes are there.
    private static bool InWindow(BusinessInterpreter interpreter, IDebugMemory memory)
    {
        ReadOnlySpan<byte> gone = interpreter.Gone;
        for (int index = 0; index < gone.Length; index++)
        {
            if (memory.Peek((uint)(interpreter.Rom.Gone + index)) != gone[index]) { return false; }
        }

        return true;
    }

    // Whether an address below SOS's kernel is Business BASIC's own code or data.
    private bool InBusinessBasic(uint address) =>
        ActiveBusiness is { } interpreter
            && address >= interpreter.Origin
            && address < interpreter.End
            && (address >= SwitchableEnd || InWindow(interpreter, this));

    // Takes a version's hooks from its assembled source, and adds its source. STOP, END (which runs into STOP) and
    // CONTROL-C all stop at Statements::StopOrEnd (STOP2), then run into its Finish (ENDCON), as running off the
    // program's end does.
    private void AddBusinessBasic(DebugInfo debug, AssemblyResult business, int origin, int size)
    {
        IReadOnlyDictionary<string, long> symbols = business.SymbolsWithHistoricalNames;
        BasicRom? rom = BasicRom.From(
            symbols,
            "MAIN",
            run: "RUN",
            resume: "CONT",
            [("STOP2", "STOP"), ("ENDCON", "ENDCON")]);

        if (rom is null)
        {
            debug.Add(new SourceMapModule(business, area: null));
            return;
        }

        byte[] gone = business.Sections[0].Bytes.Slice(rom.Gone - origin, BusinessGoneLength).ToArray();
        int errors = (int)symbols["ERRTAB"];
        int bank = (int)symbols["BASICBNK"];
        BusinessModuleAddresses modules = new(
            (int)symbols["Modules::CallModule"],
            (int)symbols["Segments::ModulesSegment"],
            (int)symbols["ModulesStart"],
            (int)symbols["ModulesXByte"]);

        // STKEND, where STKINI leaves the stack.
        byte empty = (byte)symbols["STKEND"];
        int gosub = symbols["VERSION"] == Version10 ? GosubSize10 : GosubSize;
        BusinessInterpreter interpreter = new(rom, origin, origin + size, gone, errors, bank, empty, gosub, modules);
        _businessInterpreters = [.. _businessInterpreters, interpreter];

        // Other code runs at the same addresses, the other versions' and, in other banks, SOS's drivers', and some of
        // its bytes can happen to be BASIC's. So below $A000 a version's source applies only while its own bank is in
        // the window, and from there up only while it is in memory. The window tells that while BASIC starts, before it
        // records its bank.
        bool Applies(IDebugMemory memory, uint address) =>
            InWindow(interpreter, memory) || (address >= SwitchableEnd && InBasicBank(interpreter));

        SourceMapModule module = new(business, area: null, condition: Applies);
        interpreter.Module = module;
        debug.Add(module);
    }

    // Puts the version in memory first, so a name several versions define is its own, whichever bank the window shows
    // and whatever its variables hold; returns whether another was first.
    private bool PreferActiveBusiness(DebugInfo debug)
    {
        if (ActiveBusiness is not { } active || ReferenceEquals(active, _businessInterpreters[0])) { return false; }
        BusinessInterpreter other = _businessInterpreters[0];
        if (active.Module is { } module && other.Module is { } first) { debug.Swap(first, module); }
        _businessInterpreters = [active, .. _businessInterpreters.Where(each => !ReferenceEquals(each, active))];
        return true;
    }

    // Maps the modules INVOKE has loaded. BASIC has their segment's number, 0 for none, the start of their records and
    // their bank.
    private bool ScanBasicModules(DebugInfo debug)
    {
        if (_basicModules is null) { return false; }
        if (ActiveBusiness is not { } active || Variable(active.Modules.Segment) == 0)
        {
            return _basicModules.Scan(debug, records: null, bank: 0);
        }

        int start = Variable(active.Modules.Records) | (Variable(active.Modules.Records + 1) << 8);
        return _basicModules.Scan(debug, (ushort)start, Variable(active.Modules.Bank));

        // Its zero page, or its own bank, whichever the window shows.
        byte Variable(int address) => address switch
        {
            < 0x100 => Peek((ushort)(BusinessBasicDialect.ZeroPage + address)),
            >= 0x2000 and < SwitchableEnd => _machine.Bus.PeekBank(Peek((ushort)active.Bank), (ushort)address),
            _ => Peek((ushort)address)
        };
    }

    // One of BASIC's pointers in its zero page, as a flat address.
    private int FlatPointer(int pointer)
    {
        byte xByte = Peek((ushort)(pointer - BusinessBasicDialect.XByteOffset));
        return BusinessBasicDialect.Flat(xByte, Peek((ushort)pointer) | (Peek((ushort)(pointer + 1)) << 8));
    }

    // The message of an error, the code'th of ErrorMessages' words, each ending with bit 7 set; null past its end.
    private string? ErrorMessage(int code)
    {
        if (code < 1 || ActiveBusiness is not { } interpreter) { return null; }
        using ValueStringBuilder text = new(stackalloc char[64]);
        int found = 1;
        for (int at = interpreter.Errors; at < interpreter.Errors + 0x400; at++)
        {
            byte value = Peek((ushort)at);
            if (found == code) { text.Append((char)(value & 0x7F)); }
            if ((value & 0x80) == 0) { continue; }
            if (found == code) { return text.ToString(); }
            found++;
        }

        return null;
    }
}
