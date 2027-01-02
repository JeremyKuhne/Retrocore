// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

// BASIC 7.0, for the BASIC thread and the program document. NEWSTT fetches each statement and XEQCM (GONE) starts it,
// the text pointer before the statement, as in the 64's BASIC; but the program is in RAM bank 0 and its variables,
// arrays and strings in bank 1, and FOR, GOSUB and DO keep their entries on BASIC's own stack, from TOS up to STKBOT,
// not on the 8502's. Every address comes from the SDK's assembly of BASIC 7.0, C128/Basic7.asm, when it builds the
// machine's ROM, else from the ROM's symbol file. In C64 mode the 64's BASIC takes over (C128DebugTarget.Basic64.cs):
// each member follows the mode.
internal sealed partial class C128DebugTarget
{
    private const byte RtiOpcode = 0x40;

    // NERROR's STX ERRNUM, past its STA to the MMU (three bytes), TXA (one) and BMI READYX (two): READY goes through
    // ERROR with X = $80, which is no error, and leaves at that BMI.
    private const int ErrorRecorded = 6;

    // STX ERRNUM's opcode, which checks that ErrorRecorded is where NERROR records the error.
    private const byte StxAbsoluteOpcode = 0x8E;

    // BASIC 7.0's program start, without a graphics screen and with one, TXTTAB, which holds where the program starts
    // now, and TEXT_TOP, where it ends.
    private const int BasicStart = 0x1C01;
    private const int GraphicsBasicStart = 0x4001;
    private const int ProgramStart = 0x2D;
    private const int ProgramEnd = 0x1210;

    // A RAM bank 1 address, in the machine's RAM.
    private const int BankOne = 0x10000;

    // The entries on BASIC 7.0's stack: FOR's and GOSUB's (the token, CURLIN and TXTPTR).
    private const int ForEntrySize = 18;
    private const int GosubEntrySize = 5;

    // The kernal's MSGFLG (C128/Kernal.asm), which SETMSG sets: READYX turns its messages back on, which a running program turns off.
    private const ushort MessageFlag = 0x9D;
    private const byte KernalMessages = 0x80;

    // Whether the last instruction fetched was an RTI: an interrupt taken at XEQCM returns there, which starts nothing
    // that XEQCM did not start before the interrupt.
    private bool _returnedFromInterrupt;

    private BasicRom? _basicRom;
    private IReadOnlyDictionary<string, long>? _basicSymbols;

    // The assembly of BASIC 7.0 that builds the machine's ROM, for its source module, and the directory of the
    // sources it was assembled from.
    private AssemblyResult? _basicAssembly;
    private string? _basicSdk;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 7.0 in C128 mode, and the 64's BASIC 2 in C64 mode.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => _machine.Mmu.C64Mode ? BasicDialect.C64Basic : BasicDialect.Basic7;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only while the mode's BASIC ROM is mapped: BASIC 7.0's in C128 mode, the 64's in C64 mode.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom => BasicPagedIn ? ModeBasicRom : null;

    // The BASIC of the mode the machine is in, mapped or not.
    private BasicRom? ModeBasicRom => _machine.Mmu.C64Mode ? _basic64Rom : _basicRom;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    public override bool HasBasicSource => ModeBasicRom is not null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   For a launch, which starts in 128 mode. The 128's kernal does not test RAM: BASIC 7.0 is at its prompt in
    ///   well under a second, but the screen editor's start-up and the drives' resets take longer.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 3;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the MMU maps BASIC's ROM at <c>$4000</c> in C128 mode. BASIC's routines in common RAM, CHRGET and the
    ///   bank fetches, run with other configurations, but no statement starts there. In C64 mode, while the 8502's
    ///   port maps the 64's BASIC at <c>$A000</c>, as on the 64.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => _machine.Mmu.C64Mode
        ? _machine.Bus.Area(0xA000) == C128MemoryArea.C64Basic
        : _machine.Bus.Area(0x4000) == C128MemoryArea.Basic;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RAM bank 0, where BASIC's program, page zero and its own stack are, whatever the MMU maps now; in C64 mode the
    ///   RAM the 8502 reaches, which the MMU's bank and page pointers still translate.
    ///  </para>
    /// </remarks>
    public override byte BasicPeek(ushort address) => _machine.Bus.Ram[BasicRamAddress(address)];

    /// <inheritdoc/>
    public override void BasicPoke(ushort address, byte value) =>
        _machine.Bus.Ram[BasicRamAddress(address)] = value;

    private int BasicRamAddress(ushort address) => _machine.Mmu.C64Mode ? _machine.Mmu.Translate(address) : address;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Bank 1's RAM, where BASIC 7.0's variables, arrays and strings are, but for the common RAM the RAM
    ///   configuration register shares, which is bank 0's.
    ///  </para>
    /// </remarks>
    public override byte BasicPeekBank(int bank, ushort address) => _machine.Bus.Ram[BankAddress(bank, address)];

    /// <inheritdoc/>
    public override void BasicPokeBank(int bank, ushort address, byte value) =>
        _machine.Bus.Ram[BankAddress(bank, address)] = value;

    /// <inheritdoc/>
    public override int BasicCurrentLine => BasicWord(Symbol("CURLIN"));

    /// <inheritdoc/>
    public override (int Line, int Address)? BasicStatementStart(ushort pc) =>
        !_returnedFromInterrupt && ModeBasicRom is { } rom && pc == rom.Gone
            ? (BasicCurrentLine, BasicTextPointer + 1)
            : null;

    /// <inheritdoc/>
    public override int BasicTextPointer => BasicWord(Symbol("TXTPTR"));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TOS, the most recent entry on BASIC's own stack, which runs up to STKBOT. In C64 mode the 64's BASIC saves no
    ///   stack pointer for each statement: at GONE its entries are right above the 8502's stack pointer.
    ///  </para>
    /// </remarks>
    public override int BasicStack => BasicLiveStack;

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Mmu.C64Mode
        ? 0x0100 + _machine.Processor.Registers.StackPointer + 1
        : BasicWord(Symbol("TOS"));

    /// <inheritdoc/>
    public override int BasicForSize => _machine.Mmu.C64Mode ? Basic64ForSize : ForEntrySize;

    /// <inheritdoc/>
    public override int BasicGosubSize => _machine.Mmu.C64Mode ? Basic64GosubSize : GosubEntrySize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   X is the error's number, from 1; the messages follow one another from ERR01, each one's last character with
    ///   bit 7 set, as ERSTUP counts them. A TRAP takes the error when one is set (TRAPNO's high byte not
    ///   <c>$FF</c>) while a program runs. In C64 mode the 64's BASIC reports it through ERRTAB.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        if (_machine.Mmu.C64Mode) { return Basic64Error(); }

        int code = _machine.Processor.Registers.X;
        bool handled = (BasicPeek(Symbol("RUNMOD")) & 0x80) != 0
            && BasicPeek((ushort)(Symbol("TRAPNO") + 1)) != 0xFF;

        if (code is 0 or >= 0x80 || _basicSymbols?.TryGetValue("ERR01", out long first) != true)
        {
            return (code, $"error {code}", handled);
        }

        // Past the messages before this one.
        ushort message = (ushort)first;
        for (int skipped = 1; skipped < code; skipped++)
        {
            while ((BasicRomByte(message++) & 0x80) == 0) { }
        }

        Span<char> text = stackalloc char[40];
        int length = 0;
        for (int offset = 0; length < text.Length && offset < 48; offset++)
        {
            // BREAK's message ends in a NUL and a shifted space, which the screen shows as nothing and a space.
            byte character = BasicRomByte((ushort)(message + offset));
            if ((character & 0x7F) != 0) { text[length++] = (char)(character & 0x7F); }
            if ((character & 0x80) != 0) { break; }
        }

        return (code, $"?{text[..length].TrimEnd(' ')} ERROR", handled);
    }

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        PokeBasicWord(Symbol("CURLIN"), line);
        PokeBasicWord(Symbol("TXTPTR"), textPointer);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As STKINI does, the string temporaries are emptied, subscripts allowed, CONT disallowed, BITS cleared and the
    ///   8502's stack reset; BASIC's own stack is emptied, as CLR empties it; as READYX does, the kernal's messages are
    ///   turned on and RUNMOD marks direct mode; then CURLIN does too, and the command loop, MAIN, reads a line. In C64
    ///   mode, as the 64's STKINI does.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        if (_machine.Mmu.C64Mode)
        {
            EnterBasic64Prompt(rom);
            return;
        }

        BasicPoke(Symbol("TEMPPT"), (byte)Symbol("TEMPST"));
        BasicPoke(Symbol("SUBFLG"), 0);
        BasicPoke(Symbol("BITS"), 0);
        BasicPoke(MessageFlag, KernalMessages);
        BasicPoke((ushort)(Symbol("OLDTXT") + 1), 0);
        BasicPoke(Symbol("RUNMOD"), 0);
        BasicPoke((ushort)(Symbol("CURLIN") + 1), 0xFF);
        PokeBasicWord(Symbol("TOS"), Symbol("STKBOT"));
        ProcessorRegisters registers = _machine.Processor.Registers;
        registers.StackPointer = (byte)(Symbol("STKEND") - 257);
        registers.ProgramCounter = rom.Prompt;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    /// <summary>
    ///  Assembles the SDK's source of BASIC 7.0 for the machine's ROMs and, when it builds the BASIC the machine runs,
    ///  takes BASIC's addresses from it: its page zero, and where it runs statements, stops and reports errors.
    ///  A BASIC that an SDK folder builds has them from that folder. Otherwise they are from the ROM's symbol file. A BASIC
    ///  with none of these gets no BASIC thread.
    /// </summary>
    /// <param name="sdk">The 128's sources' directory.</param>
    internal void SetBasicSymbols(string sdk)
    {
        _basicSdk = sdk;
        _basicAssembly = null;
        _basicSymbols = null;
        _basicRom = null;

        // A live BASIC's names come from the folder that builds it.
        AssemblyResult? basic = FolderBasic();
        if (basic is null)
        {
            basic = Build(() => C128SdkModules.AssembleBasicSource(sdk, BasicRevision));
            if (basic is null || !Matches(basic, C128MemoryArea.Basic, 0))
            {
                basic = Listing(sdk, "Basic7", C128MemoryArea.Basic);
            }
        }

        if (basic is null) { return; }

        _basicAssembly = basic;
        SetBasicSymbols(basic.SymbolsWithHistoricalNames);
    }

    /// <summary>
    ///  Takes the running BASIC's addresses: its page zero, and where it runs statements, stops and reports errors.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   STOP, END and the RUN/STOP key without a TRAP all reach STOP_1, which names the stop from the statement
    ///   there; the RUN/STOP key reaches it from NEWSTT, past neither statement's label. Running off the program's
    ///   last line passes NSTT5.
    ///  </para>
    /// </remarks>
    /// <param name="symbols">BASIC 7.0's symbols, with their historical names.</param>
    internal void SetBasicSymbols(IReadOnlyDictionary<string, long> symbols)
    {
        _basicSymbols = symbols;
        _basicRom = null;
        BasicRom? found = BasicRom.From(
            symbols,
            "MAIN",
            run: "RUN",
            resume: "CONT",
            [("STOP_1", "STOP"), ("NSTT5", "PRGEND")]);

        if (found is not { } rom || !symbols.TryGetValue("NERROR", out long error)) { return; }

        // The debugger stops for an error where NERROR records it, not at ERROR, which READY passes too.
        ushort recorded = (ushort)(error + ErrorRecorded);
        if (BasicRomByte(recorded) != StxAbsoluteOpcode) { return; }
        _basicRom = rom with { Error = recorded };
    }

    // Whether an address is in BASIC's routines in RAM: BASIC 7.0's in common RAM, CHRGET to the fetches before ZERO,
    // or in C64 mode the 64's CHRGET in page zero, to CHRRTS.
    private bool InBasicRam(ushort address)
    {
        (IReadOnlyDictionary<string, long>? symbols, string last, int past) = _machine.Mmu.C64Mode
            ? (_basic64Symbols, "CHRRTS", 1)
            : (_basicSymbols, "ZERO", 0);

        return symbols is not null
            && symbols.TryGetValue("CHRGET", out long first)
            && symbols.TryGetValue(last, out long end)
            && address >= first
            && address < end + past;
    }

    // A symbol of the mode's BASIC.
    private ushort Symbol(string name)
    {
        bool c64 = _machine.Mmu.C64Mode;
        IReadOnlyDictionary<string, long>? symbols = c64 ? _basic64Symbols : _basicSymbols;
        return symbols?.TryGetValue(name, out long value) == true
            ? (ushort)value
            : throw new InvalidOperationException(c64
                ? $"BASIC's {name} is not known without the source of the 64's BASIC, C64/Basic.asm, or the ROM's symbol file."
                : $"BASIC's {name} is not known without the source of BASIC 7.0, C128/Basic7.asm, or the ROM's symbol file.");
    }

    // A RAM bank's address in the machine's RAM: bank 1's but in common RAM, which is bank 0's.
    private int BankAddress(int bank, ushort address) =>
        bank == 1 && !_machine.Mmu.Common(address) ? BankOne | address : address;

    // A byte of BASIC's ROM, whatever the MMU maps at its address now.
    private byte BasicRomByte(ushort address) => _machine.Bus.PeekRom(C128MemoryArea.Basic, address) ?? 0;

    private int BasicWord(ushort address) => BasicPeek(address) | (BasicPeek((ushort)(address + 1)) << 8);

    private void PokeBasicWord(ushort address, int value)
    {
        BasicPoke(address, (byte)value);
        BasicPoke((ushort)(address + 1), (byte)(value >> 8));
    }
}
