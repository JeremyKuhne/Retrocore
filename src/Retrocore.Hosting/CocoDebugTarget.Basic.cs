// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.M6809;
using Retrocore.Machines.Coco;

namespace Retrocore.Hosting;

// The Color Computer's BASIC, for the BASIC thread and the program document: Color BASIC, with Extended and Disk
// Extended Color BASIC's words when their ROMs are fitted, and on the CoCo 3 Super Extended Color BASIC's. The CoCo 3
// copies its ROM into the RAM under it and patches the copy, so its hooks are the CoCo 3 build's addresses, in RAM.
// Every statement starts at Color BASIC's GONE2: its own loop calls it, and so do the loops Extended
// BASIC's XVEC20 and Disk BASIC 1.1's DVEC20 put in its place. There the statement's first
// character is fetched, and TINPTR holds the colon before it, or the previous line's end. The 6809 keeps
// words high byte first.
internal sealed partial class CocoDebugTarget
{
    // Color BASIC's direct page and page 1, from ColorBasicEquates.asm.
    private const ushort ArrayFlag = 0x08;
    private const ushort TempPointer = 0x0B;
    private const ushort StringFloor = 0x21;
    private const ushort ContinuePointer = 0x2D;
    private const ushort StatementPointer = 0x2F;
    private const ushort Device = 0x6F;
    private const ushort CurrentLine = 0x68;
    private const ushort TextPointer = 0xA6;
    private const ushort StringStack = 0x01A9;

    // Super Extended BASIC's ON ERR and ON BRK, from Coco3Equates.asm: the lines they go to, the last error's code
    // and line, which ERNO and ERLIN return.
    private const ushort OnBreakLine = 0xFE0C;
    private const ushort OnErrorLine = 0xFE0E;
    private const ushort LastError = 0xFE10;
    private const ushort LastErrorLine = 0xFE13;

    // The errors' two letters, by code / 2: Color BASIC's, then Extended BASIC's from 50, Disk BASIC's from 54 and
    // Super Extended BASIC's from 76.
    private static readonly string[] s_errors =
    [
        "NF", "SN", "RG", "OD", "FC", "OV", "OM", "UL", "BS", "DD", "/0", "ID", "TM", "OS", "LS", "ST", "CN", "FD",
        "AO", "DN", "IO", "FM", "NO", "IE", "DS", "UF", "NE", "BR", "DF", "OB", "WP", "FN", "FS", "AE", "FO", "SE",
        "VF", "ER", "HR", "HP"
    ];

    // ELSE's token, which CRUNCH stores after a colon.
    private const byte ElseToken = 0x84;

    private BasicRom? _basicRom;

    // Where Extended BASIC's statement loop runs CLOAD and CSAVE without GONE2; none without Extended BASIC's source.
    private ushort[] _cassetteStarts = [];

    // XVEC20_RUN, where Extended BASIC's loop fetches a statement's first character and runs it.
    private ushort _cassetteRun;

    // ONTRAP_UL_RAISE, where the CoCo 3 raises ?UL ERROR for a missing ON ERR or ON BRK line past ERROR's hook; none
    // on a CoCo 1 or 2.
    private ushort _unhookedError;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => _machine.Model switch
    {
        _ when Dragon => BasicDialect.DragonBasicWith(HasDragonDosWords),
        _ when Coco3 => BasicDialect.SuperExtendedColorBasicWith(DiskBasicVersion),
        CocoModel.Cp400 when HasMakersDiskBasic => BasicDialect.Cp450DiskBasic,
        CocoModel.Cd6809 when HasMakersDiskBasic => BasicDialect.CodimexDiskBasic,

        // Disk BASIC's start-up puts Color and Extended BASIC's own words back.
        CocoModel.Microsep1600 when DiskBasicVersion == 0 => BasicDialect.MicrosepBasic,
        _ => BasicDialect.ColorBasicWith(_machine.Bus.HasExtendedBasic, DiskBasicVersion)
    };

    /// <inheritdoc/>
    public override BasicRom? BasicRom => Dragon ? DragonBasicRom : _basicRom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Dragon's BASIC has no source, and is given only while its code is in memory.
    ///  </para>
    /// </remarks>
    public override bool BasicRomInMemory => Dragon;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every Dragon ROM has its routines at the same addresses, so none needs a source, though it has no command
    ///   table in RAM until it starts.
    ///  </para>
    /// </remarks>
    public override bool HasBasicSource => Dragon || base.HasBasicSource;

    /// <inheritdoc/>
    public override int BasicCurrentLine => Word(CurrentLine);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TINPTR: the colon before the statement, or the zero that ends the line before it, past which come
    ///   the line's link and number.
    ///  </para>
    /// </remarks>
    public override int BasicTextPointer
    {
        get
        {
            int pointer = Word(StatementPointer);
            return Peek((ushort)pointer) == 0 ? pointer + 4 : pointer;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Most statements start at GONE2, which the statement loops call, with TINPTR before the statement. IF also
    ///   jumps there to run what follows THEN or ELSE, with TINPTR still before the IF: a THEN's statements are the IF
    ///   statement's own, and an ELSE's start the statement CRUNCH made of <c>:ELSE</c>. Extended BASIC's loop, and
    ///   Disk BASIC 1.1's, run CLOAD and CSAVE without GONE2, from <c>XVEC20_CLOAD</c> and <c>XVEC20_CSAVE</c>.
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc)
    {
        if (Dragon && (pc & DragonRomMask) != DragonStatement) { return null; }
        if (BasicRom is not { } rom) { return null; }
        if (Array.IndexOf(_cassetteStarts, pc) >= 0) { return (BasicCurrentLine, BasicTextPointer + 1); }
        if (pc != rom.Gone) { return null; }

        // The loops leave CHARAD at the statement's first character, past any spaces; IF leaves it past THEN or ELSE.
        int start = BasicTextPointer + 1;
        int first = start;
        while (Peek((ushort)first) == ' ') { first++; }
        int at = Word(TextPointer);
        if (at <= first) { return (BasicCurrentLine, start); }
        int before = at - 1;
        while (before > start && Peek((ushort)before) == ' ') { before--; }
        return Peek((ushort)before) == ElseToken ? (BasicCurrentLine, before) : null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Color BASIC saves no stack pointer for each statement; at GONE2 its stack is under the call's return, and
    ///   where Extended BASIC's loop runs CLOAD and CSAVE itself, right at the stack pointer.
    ///  </para>
    /// </remarks>
    public override int BasicStack => BasicLiveStack;

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.S
        + (Array.IndexOf(_cassetteStarts, _machine.Processor.Registers.PC) >= 0 ? 0 : 2);

    /// <inheritdoc/>
    public override int BasicForSize => 18;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   GOSUB pushes its token, line and place over the return to the statement loop, and RETURN returns through
    ///   that address once it pulls them, so each GOSUB takes seven bytes.
    ///  </para>
    /// </remarks>
    public override int BasicGosubSize => 7;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Color BASIC has no error handler. The CoCo 3's ERROR goes first to <c>ERROR20</c>, which, with ON ERR set and
    ///   a program running, goes on at ON ERR's line instead. When that line, or ON BRK's, is missing,
    ///   <c>ONTRAP_UL</c> raises ?UL ERROR in the line that set the trap past ERROR's hook, so ON ERR does not take it.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.B;
        if (Dragon) { return DragonBasicError(code); }
        string message = code / 2 < s_errors.Length ? $"?{s_errors[code / 2]} ERROR" : $"error {code}";
        bool unhooked = _machine.Processor.Registers.PC == _unhookedError;
        bool handled = Coco3 && !unhooked && Word(CurrentLine) != 0xFFFF && Word(OnErrorLine) != 0;
        return (code, message, handled);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At GONE2 the statement's first character is already fetched, so it is fetched again from the new
    ///   place: <c>CHARAD</c> moves past the spaces to it, A holds it, and the zero flag says whether the statement is
    ///   empty. Where Extended BASIC's loop was about to run CLOAD or CSAVE, it goes back to <c>XVEC20_RUN</c>
    ///   instead, which fetches the character and runs the statement, as those return to its loop.
    ///  </para>
    ///  <para>
    ///   Before a line's first statement TINPTR holds the zero that ends the line before, as the loops leave it, and
    ///   not the line number's low byte, which may itself be zero, or anything that is not a colon for CONT.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        PokeWord(CurrentLine, line);
        PokeWord(StatementPointer, Peek((ushort)textPointer) == ':' ? textPointer : textPointer - 4);
        int at = textPointer + 1;
        while (Peek((ushort)at) == ' ') { at++; }
        M6809Registers registers = _machine.Processor.Registers;
        if (Array.IndexOf(_cassetteStarts, registers.PC) >= 0 && _cassetteRun != 0)
        {
            PokeWord(TextPointer, at - 1);
            registers.PC = _cassetteRun;
            _machine.Processor.Registers = registers;
            return;
        }

        PokeWord(TextPointer, at);
        byte first = Peek((ushort)at);
        registers.A = first;
        byte zero = (byte)M6809ConditionCode.Zero;
        registers.CC = first == 0 ? (byte)(registers.CC | zero) : (byte)(registers.CC & ~zero);
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The CoCo 3 runs its ROM's copy in RAM, in blocks <c>$3C-$3E</c> and <c>$3F</c> to <c>$FDFF</c>, which BASIC's
    ///   own map puts at <c>$8000</c>: those are its interpreter, as long as that map is in place. A Dragon 64's 64K mode
    ///   runs its other ROM's copy, at <c>$C000</c>.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address)
    {
        if (_machine.Bus.Area((ushort)address) is CocoMemoryArea.ColorBasic
            or CocoMemoryArea.ExtendedBasic
            or CocoMemoryArea.DragonBasic
            or CocoMemoryArea.HighRom
            or CocoMemoryArea.Cartridge)
        {
            return true;
        }

        if (Dragon) { return address is >= DragonHighRom and < 0xFF00 && DragonBasicOrigin == DragonHighRom; }
        int page = (int)(address >> 13);
        return Coco3 && address is >= 0x8000 and < 0xFE00 && _machine.Bus.Gime?.Block(page) == 0x38 + page;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As <c>RSTSTK</c> does, the stack starts at the bottom of string space with a zero under it, which
    ///   <c>FNDFOR</c> stops at, and the string stack and CONT are cleared; then the prompt shows OK. On the CoCo 3,
    ///   as its <c>RSTSTK20</c> does, ON ERR and ON BRK go off and ERNO and ERLIN show no error. DragonDOS's ERROR GOTO
    ///   goes off, as at RUN.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        ushort stack = (ushort)(Word(StringFloor) - 1);
        Poke(stack, 0);
        PokeWord(TempPointer, StringStack);
        PokeWord(ContinuePointer, 0);
        Poke(ArrayFlag, 0);
        Poke(Device, 0);
        PokeWord(CurrentLine, 0xFFFF);
        if (Coco3)
        {
            PokeWord(OnBreakLine, 0);
            PokeWord(OnErrorLine, 0);
            PokeWord(LastErrorLine, 0);
            Poke(LastError, 0xFF);
        }

        if (HasErrorGoto) { Poke(ErrorGotoFlag, 0); }

        M6809Registers registers = _machine.Processor.Registers;
        registers.S = stack;
        registers.PC = rom.Prompt;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    // Disk BASIC's version when its ROM is in the slot, else 0.
    private int DiskBasicVersion =>
        _machine.Bus.DiskController is { } controller && ReferenceEquals(_machine.Bus.CartridgeRom, controller.Rom)
            ? CocoSdkModules.DiskVersionOf(controller.Rom.Bytes) ?? 11
            : 0;

    // Whether the disk ROM in the slot is a clone maker's own, not one of Tandy's.
    private bool HasMakersDiskBasic => DiskBasicVersion != 0
        && _machine.Bus.DiskController is { } controller
        && CocoSdkModules.DiskVersionOf(controller.Rom.Bytes) is null;

    // Where Color BASIC runs statements, stops and reports errors, from its source's symbols.
    private static BasicRom? ColorBasicRom(IReadOnlyDictionary<string, long> symbols)
    {
        string[] labels = ["GONE2", "OKPRMT", "ERROR", "RUN", "CONT", "STOP", "END", "ENDPRG"];
        if (!labels.All(symbols.ContainsKey)) { return null; }
        ushort At(string label) => (ushort)symbols[label];
        return new BasicRom(
            StatementStart: At("GONE2"),
            Gone: At("GONE2"),
            Prompt: At("OKPRMT"),
            Error: At("ERROR"),
            Run: At("RUN"),
            Continue: At("CONT"),
            Stops: new Dictionary<ushort, string>
            {
                [At("STOP")] = BasicRom.StopOrBreak,
                [At("END")] = "END",
                [At("ENDPRG")] = "PRGEND"
            });
    }

    // Where Extended BASIC's statement loop runs CLOAD and CSAVE itself, and where it runs a statement, from its symbols.
    private void SetCassetteStarts(IReadOnlyDictionary<string, long> symbols)
    {
        string[] cassette = ["XVEC20_CLOAD", "XVEC20_CSAVE"];
        _cassetteStarts = [.. cassette.Where(symbols.ContainsKey).Select(label => (ushort)symbols[label])];
        _cassetteRun = symbols.TryGetValue("XVEC20_RUN", out long run) ? (ushort)run : (ushort)0;
    }

    private int Word(ushort address) => (Peek(address) << 8) | Peek((ushort)(address + 1));

    private void PokeWord(ushort address, int value)
    {
        Poke(address, (byte)(value >> 8));
        Poke((ushort)(address + 1), (byte)value);
    }
}
