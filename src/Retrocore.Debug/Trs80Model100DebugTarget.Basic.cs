// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Debug;

// Model 100 BASIC: the BASIC thread, from the SDK's source of the ROM that is running.
internal sealed partial class Trs80Model100DebugTarget
{
    // BASIC's variables, from the ROM's source (Equates.asm), and the error hook, which the menu clears to start a
    // program and TEXT, TELCOM, ADDRSS, SCHEDL and MENU set.
    private const ushort ErrorHook = 0xF652;

    // The block the cold start copies from RAMIMG to RAM, which holds the ROM's code that runs there (RST 7.5's hook,
    // OUT's and INP's) among its variables: BASIC runs only in the main ROM and this, so the PC anywhere else, the
    // option ROM included, is another program.
    private const ushort RamCode = 0xF5F0;
    private const int RamCodeSize = 0x90;
    private const ushort CurrentLine = 0xF67A;
    private const ushort StackTop = 0xF678;
    private const ushort SavedStack = 0xFB9D;
    private const ushort TempPointer = 0xFB69;
    private const ushort FirstTemporary = 0xFB6B;
    private const ushort OnErrorLine = 0xFBA5;
    private const ushort InErrorHandler = 0xFBA7;

    // What entering the prompt clears besides the stack: the error hook, as the menu's start of BASIC does; then as
    // STKINI does, the user functions' and parameters' words and two flags; and as FINPRT does, the file output goes
    // to ($FC8C, MBASIC's PTRFIL) and the printer flag (PRTFLG).
    private static readonly ushort[] s_clearedWords = [ErrorHook, 0xFBD4, 0xFBD6, 0xFBDB, 0xFBE4, 0xFC8C];
    private static readonly ushort[] s_clearedBytes = [0xFBE1, 0xFB96, 0xF675];

    // The stack's entries: FOR's, always 25 bytes; GOSUB's, its token, two bytes, the line and the text pointer.
    private const int ForEntrySize = 25;
    private const int GosubEntrySize = 7;
    private const byte ForToken = 0x81;
    private const byte GosubToken = 0x8C;
    private const int MaximumStackEntries = 256;

    // SAVTXT: the statement an error's RESUME and CONT go back to, which NEWSTT sets before GONE.
    private const ushort SavedText = 0xFB9B;

    // TXTTAB: the program's first line.
    private const ushort TextStart = 0xF67C;

    private BasicRom? _basicRom;

    // ERRTAB's two letters for each code, as ERRMOR finds them, codes 1-22 and then the files' from 50; and the menu's
    // and BASIC's command loop's entries, which say whether BASIC is the program running.
    private int _errorLetters;
    private ushort _menu;
    private ushort _main;

    // The menu's error hook while it reads keys, set after the one MENU sets as it draws the menu.
    private ushort _menuKeys;

    // Whether BASIC is the program running, as the CPU last passed the menu or BASIC's command loop and statements,
    // starting from memory's reading when the ROM's source is added; null without the source.
    private bool? _inBasic;

    /// <inheritdoc/>
    public BasicRom? BasicRom => _basicRom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine starts at the menu, where RETURN on its first entry, BASIC, enters BASIC.
    ///  </para>
    /// </remarks>
    public double BasicBootSeconds => 15;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only while the menu shows its files, as its error hook says (MENU's, then L_5906's): a RAM image can start the machine in another program, such
    ///   as TEXT on a file BASIC's EDIT opened, where RETURN would change the file.
    ///  </para>
    /// </remarks>
    public bool PressesReturnForPrompt => _basicRom is null
        || (_inBasic != true && Word(ErrorHook) is var hook && (hook == _menu || hook == _menuKeys));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC is the program running: the CPU last passed BASIC rather than the menu, no program's error hook is set,
    ///   and the PC is in the main ROM or the ROM's block in RAM. TEXT, TELCOM, ADDRSS, SCHEDL and the menu set the
    ///   hook, and BASIC itself only while CLOAD reads the tape. A program in RAM or the option ROM has the PC there,
    ///   though one in RAM reads as BASIC while it calls the main ROM.
    ///  </para>
    /// </remarks>
    public bool BasicPagedIn => _inBasic != false && Word(ErrorHook) == 0 && InBasicsCode();

    /// <inheritdoc/>
    public int BasicCurrentLine => Word(CurrentLine);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The current line is $FFFF at the menu and in every program it runs, so BASIC is at its prompt only while it is
    ///   the program running, as <see cref="BasicPagedIn"/> says. That is known from the CPU: the menu runs from MENU,
    ///   the loop it starts every program from, and BASIC's prompt and statements pass READY, MAIN and GONE.
    ///  </para>
    ///  <para>
    ///   Until the CPU passes one of them, from when the ROM's source is added, memory says. A launch from a RAM image
    ///   adds it at reset, where memory says until the warm start reaches the menu or BASIC; a launch that boots first,
    ///   to place files or a program, adds it where the boot stopped, and with the PC outside BASIC's code it is not
    ///   BASIC, since a .CO program the menu started leaves memory as BASIC's prompt does.
    ///  </para>
    /// </remarks>
    public bool BasicInDirectMode => _inBasic is not null
        ? BasicPagedIn && BasicCurrentLine == 0xFFFF
        : BasicDialect.Model100.InDirectMode(new TargetBasicMemory(this));

    /// <inheritdoc/>
    public int BasicTextPointer => _machine.Processor.Registers.HL;

    /// <inheritdoc/>
    public int BasicStack => Word(SavedStack);

    /// <inheritdoc/>
    public int BasicLiveStack => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public int BasicForSize => ForEntrySize;

    /// <inheritdoc/>
    public int BasicGosubSize => GosubEntrySize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From the stack NEWSTT saved as the statement began, past FOR's entries: a GOSUB's entry has two bytes after its
    ///   token, then the line and the text pointer.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            int at = BasicStack;
            for (int count = 0; count < MaximumStackEntries && at < 0xFFF8; count++)
            {
                switch (Peek((ushort)at))
                {
                    case ForToken:
                        at += ForEntrySize;
                        break;
                    case GosubToken:
                        gosubs.Add((Word(at + 3), Word(at + 5)));
                        at += GosubEntrySize;
                        break;
                    default:
                        return gosubs;
                }
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The message is the ROM's, such as <c>?SN Error</c>: the code's two letters from ERRTAB, as ERRMOR picks them,
    ///   <c>UE</c> for a code with none.
    ///  </para>
    /// </remarks>
    public (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.E;
        int index = code switch
        {
            < 0x17 => code,
            >= 0x32 and < 0x3B => code - 0x1B,
            _ => 0x30 - 0x1B
        };

        byte[] rom = _machine.Roms.Main;
        int at = _errorLetters + (index * 2);
        string letters = $"{(char)rom[at]}{(char)rom[at + 1]}";
        bool handled = Word(OnErrorLine) != 0 && Peek(InErrorHandler) == 0;
        return (code, $"?{letters} Error", handled);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SAVTXT moves too, as NEWSTT would have set it, so an error in the new statement RESUMEs and CONTinues there:
    ///   to the colon before a statement, and for a line's first, which GONE reaches with the text pointer on the line
    ///   number's high byte, to the zero that ends the line before, which RUN's start keeps before the first line.
    ///  </para>
    /// </remarks>
    public void SetBasicStatement(int line, int textPointer)
    {
        int saved = IsLineStart(textPointer - 3) ? textPointer - 4 : textPointer;
        Poke(SavedText, (byte)saved);
        Poke((ushort)(SavedText + 1), (byte)(saved >> 8));
        Poke(CurrentLine, (byte)line);
        Poke((ushort)(CurrentLine + 1), (byte)(line >> 8));
        I8080Registers registers = _machine.Processor.Registers;
        registers.HL = (ushort)textPointer;
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the menu's start of BASIC clears the error hook, then as STKINI does: the stack starts below STKTOP with a
    ///   zero word at its base, which FNDFOR stops at, the string temporaries are freed, the user functions' state is
    ///   cleared, and output goes back to the screen; direct mode is marked. READY then prints Ok, as after an error.
    ///  </para>
    /// </remarks>
    public void EnterBasicPrompt(BasicRom rom)
    {
        ushort stack = (ushort)(Word(StackTop) - 2);
        Poke(stack, 0);
        Poke((ushort)(stack + 1), 0);
        Poke(SavedStack, (byte)stack);
        Poke((ushort)(SavedStack + 1), (byte)(stack >> 8));
        Poke(TempPointer, (byte)(FirstTemporary & 0xFF));
        Poke((ushort)(TempPointer + 1), (byte)(FirstTemporary >> 8));
        foreach (ushort word in s_clearedWords)
        {
            Poke(word, 0);
            Poke((ushort)(word + 1), 0);
        }

        foreach (ushort flag in s_clearedBytes) { Poke(flag, 0); }
        Poke(CurrentLine, 0xFF);
        Poke((ushort)(CurrentLine + 1), 0xFF);
        I8080Registers registers = _machine.Processor.Registers;
        registers.SP = stack;
        registers.PC = rom.Prompt;
        _machine.Processor.Registers = registers;
        _calls.Reset();
        _inBasic = true;
    }

    // Notes, at an instruction, whether BASIC is the program running: the menu's entry says not, BASIC's command loop
    // and statements say so.
    private void TrackBasic()
    {
        if (_basicRom is not { } rom) { return; }
        ushort pc = _machine.Processor.Registers.PC;
        if (_machine.Bus.Area(pc) != Trs80Model100MemoryArea.Rom) { return; }
        if (pc == _menu)
        {
            _inBasic = false;
        }
        else if (pc == rom.Prompt || pc == _main || pc == rom.Gone)
        {
            _inBasic = true;
        }
    }

    // The ROM's BASIC addresses. STOP and END reach CONSTP, BREAK between statements too, and BREAK in INPUT and LINE
    // INPUT enters at STPEND, so each says BREAK unless the statement is STOP or END; ENDCON ends a program that runs
    // off its last line.
    private void AddBasic(AssemblyResult result)
    {
        IReadOnlyDictionary<string, long> symbols = result.Symbols;
        if (!symbols.TryGetValue("MENU", out long menu)
            || !symbols.TryGetValue("MAIN", out long main)
            || !symbols.TryGetValue("ERRTAB", out long errors)
            || !symbols.TryGetValue("L_5906", out long keys))
        {
            return;
        }

        _basicRom = BasicRom.From(
            symbols,
            "READY",
            run: "ST_RUN",
            resume: "ST_CONT",
            [("CONSTP", "CONSTP"), ("STPEND", "CONSTP"), ("ENDCON", "ENDCON")]);

        _menu = (ushort)menu;
        _main = (ushort)main;
        _menuKeys = (ushort)keys;

        // ERRMOR finds a code's letters from ERRTAB-2, the first code being 1.
        _errorLetters = (int)errors - 2;

        // From here the CPU's movements say; until then, memory: at the menu, or at BASIC's prompt as a RAM image left
        // it, read where the launch left the PC (BasicInDirectMode's remarks).
        _inBasic = InBasicsCode() && BasicDialect.Model100.InDirectMode(new TargetBasicMemory(this));
    }

    // Whether a line of the program starts at the address, from BASIC's text along the lines' links.
    private bool IsLineStart(int address)
    {
        int at = Word(TextStart);
        for (int count = 0; count < 0x10000 && at is > 0 and < 0xFFFF && Word(at) != 0; count++)
        {
            if (at == address) { return true; }
            int next = Word(at);
            if (next <= at) { return false; }
            at = next;
        }

        return false;
    }

    // Whether the PC is where BASIC's code runs: the main ROM, or the ROM's block in RAM.
    private bool InBasicsCode()
    {
        ushort pc = _machine.Processor.Registers.PC;
        return _machine.Bus.Area(pc) == Trs80Model100MemoryArea.Rom || pc - RamCode is >= 0 and < RamCodeSize;
    }

    private int Word(int address) => Peek((ushort)address) | (Peek((ushort)(address + 1)) << 8);
}
