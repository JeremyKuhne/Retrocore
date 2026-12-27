// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

// MSX BASIC: the BASIC thread, for the BASIC 1.0 in the SVI-728's ROM, whose routines are found by address, so that a
// dump needs no source. BASIC 2.1, 3.0 and 4.0 have them, and the work area, at the same addresses. The variables are
// the MSX2 Technical Handbook's work area, from its appendix.
internal sealed partial class MsxDebugTarget
{
    private const ushort StatementStart = 0x4601;
    private const ushort StatementTable = 0x392E;

    // CURLIN, and TEMPPT and the first of its descriptors.
    private const ushort CurrentLine = 0xF41C;
    private const ushort TemporariesPointer = 0xF678;
    private const ushort FirstTemporary = 0xF67A;

    // BASIC's work area is from here up, in it BASROM, which isn't 0 while the program is a cartridge's.
    private const ushort WorkArea = 0xF380;
    private const ushort ProgramInCartridge = 0xFBB1;

    // What the ROM's stack reset at $62F0 clears besides the stack: the words and bytes of user functions, PTRFIL,
    // which output goes to, SUBFLG, and the printer's flag, PRTFLG.
    private static readonly ushort[] s_clearedWords = [0xF6E4, 0xF6E6, 0xF74E, 0xF7BA, 0xF864];
    private static readonly ushort[] s_clearedBytes = [0xF6A5, 0xF7B7, 0xF416];

    // The stack's entries: FOR's, and GOSUB's: its token, a word, the line and the text pointer.
    private const int ForEntrySize = 25;
    private const int GosubEntrySize = 7;
    private const int MaximumStackEntries = 256;

    // Each of ERROR's codes, 1-25 and 50-59, as the ROM's message table has them, and Disk BASIC's from 60.
    private static readonly string[] s_errors =
    [
        "NEXT without FOR", "Syntax error", "RETURN without GOSUB", "Out of DATA", "Illegal function call", "Overflow",
        "Out of memory", "Undefined line number", "Subscript out of range", "Redimensioned array", "Division by zero",
        "Illegal direct", "Type mismatch", "Out of string space", "String too long", "String formula too complex",
        "Can't CONTINUE", "Undefined user function", "Device I/O error", "Verify error", "No RESUME",
        "RESUME without error", UnprintableError, "Missing operand", "Line buffer overflow"
    ];

    private static readonly string[] s_fileErrors =
    [
        "FIELD overflow", "Internal error", "Bad file number", "File not found", "File already open", "Input past end",
        "Bad file name", "Direct statement in file", "Sequential I/O only", "File not OPEN", "Bad FAT", "Bad file mode",
        "Bad drive name", "Bad sector number", "File still open", "File already exists", "Disk full", "Too many files",
        "Disk write protected", "Disk I/O error", "Disk offline", "Rename across disk"
    ];

    private const string UnprintableError = "Unprintable error";
    private const int FirstFileError = 50;

    // STOP, END and Ctrl-STOP all pass $63F4, Ctrl-STOP at INPUT $63FE, and each goes on to $6401, which a program that
    // runs off its last line reaches too.
    private static readonly BasicRom s_basicRom = new(
        StatementStart,
        Gone: 0x4640,
        Prompt: 0x411F,
        Error: 0x406F,
        Run: 0x479E,
        Continue: 0x6424,
        new Dictionary<ushort, string> { [0x63F4] = "CONSTP", [0x63FE] = "CONSTP", [0x6401] = "ENDCON" });

    private bool? _basicKnown;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => BasicDialect.Msx;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Null when the ROM's BASIC is at other addresses than the SVI-728's: <c>GONE</c> pushes <c>NEWSTT</c>'s address to return to, and
    ///   loads the statement table's.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom => (_basicKnown ??= Known(address => _machine.Bus.Bios[address])) ? s_basicRom : null;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the CPU sees BASIC at <c>$4000</c>: the disk interface's ROM takes its place while a disk is read, and RAM
    ///   does under MSX-DOS.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => Known(address => Peek(address));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The extension ROM, the disk interface's and the RAM disk each have other memory in the place of the program, or of
    ///   the work area, at times. A cartridge's BASIC program stays in the cartridge.
    ///  </para>
    /// </remarks>
    public override bool BasicProgramPagedIn
    {
        get
        {
            MsxBus bus = _machine.Bus;
            if (!bus.IsStartingRam(WorkArea)) { return false; }
            ushort program = (ushort)Word(BasicDialect.Msx.Pointers.ProgramStart);
            return Peek(ProgramInCartridge) == 0
                ? bus.IsStartingRam(program)
                : bus.AreaAt(program) is MsxMemoryArea.Cartridge or MsxMemoryArea.Cartridge2;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Disk BASIC takes longer, and asks for the date unless a clock has it. The Panasonics start more slowly
    ///   without their drive too.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => _machine.Bus.DiskInterface is null && _machine.Bus.Firmware is null
        ? 15
        : 40;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => _machine.Bus.DiskInterface is not null && !IsMsx2;

    /// <inheritdoc/>
    public override int BasicTextPointer => _machine.Processor.Registers.HL;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SAVSTK, the stack as the statement began.
    ///  </para>
    /// </remarks>
    public override int BasicStack => Word(MsxBasicDialect.SavedStack);

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override int BasicForSize => ForEntrySize;

    /// <inheritdoc/>
    public override int BasicGosubSize => GosubEntrySize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Those of <c>ON INTERVAL</c>, <c>ON KEY</c> and the other events are on the stack as GOSUB's are.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            int at = BasicStack;
            for (int count = 0; count < MaximumStackEntries && at < 0xFFF8; count++)
            {
                int token = Peek((ushort)at);
                if (token == BasicDialect.Msx.StackForToken)
                {
                    at += ForEntrySize;
                }
                else if (token == BasicDialect.Msx.StackGosubToken)
                {
                    gosubs.Add((Word(at + 3), Word(at + 5)));
                    at += GosubEntrySize;
                }
                else
                {
                    break;
                }
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.E;
        string message = code switch
        {
            >= 1 when code <= s_errors.Length => s_errors[code - 1],
            >= FirstFileError when code < FirstFileError + s_fileErrors.Length => s_fileErrors[code - FirstFileError],
            _ => UnprintableError
        };

        // ON ERROR GOTO takes an error unless one is being handled.
        MsxBasicDialect dialect = MsxBasicDialect.Instance;
        return (code, message, Word(dialect.ErrorLine) != 0 && Peek((ushort)dialect.ErrorFlag) == 0);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SAVTXT moves too, as NEWSTT would have set it, so an error in the new statement RESUMEs and CONTinues there.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        SetWord(MsxBasicDialect.SavedText, MicrosoftSavedText.For(Word, Word(BasicDialect.Msx.Pointers.ProgramStart), textPointer));
        SetWord(CurrentLine, line);
        Z80Registers registers = _machine.Processor.Registers;
        registers.HL = (ushort)textPointer;
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM's stack reset does: the stack starts below STKTOP with a zero word at its base, which ends the search
    ///   for a FOR entry, and the string temporaries are freed, the user functions' state is cleared and output goes to
    ///   the screen. Direct mode is marked.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        int stack = Word(MsxBasicDialect.StackTop) - 2;
        SetWord(stack, 0);
        SetWord(MsxBasicDialect.SavedStack, stack);
        SetWord(TemporariesPointer, FirstTemporary);
        foreach (ushort word in s_clearedWords) { SetWord(word, 0); }
        foreach (ushort flag in s_clearedBytes) { Poke(flag, 0); }
        SetWord(CurrentLine, 0xFFFF);
        Z80Registers registers = _machine.Processor.Registers;
        registers.SP = (ushort)stack;
        registers.PC = rom.Prompt;
        _machine.Processor.Registers = registers;
        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The BIOS, BASIC, a cartridge and the disk interface's ROM, which a BASIC step into machine code steps over: all
    ///   that is not RAM.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) => _machine.Bus.AreaAt((ushort)address) != MsxMemoryArea.Ram;

    // Whether BASIC's statement loop is in memory where the SVI-728's is.
    private static bool Known(Func<ushort, byte> read)
    {
        // RST $10, LD DE,NEWSTT and PUSH DE at GONE, then LD HL,nn with the table's address.
        const ushort TableLoad = 0x465D;
        return read(0x4640) == 0xD7
            && read(0x4641) == 0x11
            && read(0x4642) == (StatementStart & 0xFF)
            && read(0x4643) == StatementStart >> 8
            && read(TableLoad) == 0x21
            && read(TableLoad + 1) == (StatementTable & 0xFF)
            && read(TableLoad + 2) == StatementTable >> 8;
    }

    private int Word(int address) => Peek((ushort)address) | (Peek((ushort)(address + 1)) << 8);

    private void SetWord(int address, int value)
    {
        Poke((ushort)address, (byte)value);
        Poke((ushort)(address + 1), (byte)(value >> 8));
    }
}
