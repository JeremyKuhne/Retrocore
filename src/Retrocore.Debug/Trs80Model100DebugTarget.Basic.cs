// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;

namespace Retrocore.Debug;

// Model 100 BASIC: the BASIC thread, from the SDK's source of the ROM that is running.
internal sealed partial class Trs80Model100DebugTarget
{
    // BASIC's variables, from the ROM's source (Equates.asm).
    private const ushort CurrentLine = 0xF67A;
    private const ushort StackTop = 0xF678;
    private const ushort SavedStack = 0xFB9D;
    private const ushort TempPointer = 0xFB69;
    private const ushort FirstTemporary = 0xFB6B;
    private const ushort OnErrorLine = 0xFBA5;
    private const ushort InErrorHandler = 0xFBA7;

    // What STKINI clears besides the stack: the user functions' and parameters' words, and two flags.
    private static readonly ushort[] s_clearedWords = [0xFBD4, 0xFBD6, 0xFBDB, 0xFBE4];
    private static readonly ushort[] s_clearedBytes = [0xFBE1, 0xFB96];

    // The stack's entries: FOR's, always 25 bytes; GOSUB's, its token, two bytes, the line and the text pointer.
    private const int ForEntrySize = 25;
    private const int GosubEntrySize = 7;
    private const byte ForToken = 0x81;
    private const byte GosubToken = 0x8C;
    private const int MaximumStackEntries = 256;

    // ERRTAB's two letters for each code, as ERRMOR finds them: codes 1-22, then the files' from 50.
    private const int ErrorLetters = 0x031A;

    private BasicRom? _basicRom;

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
    public int BasicCurrentLine => Word(CurrentLine);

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
        string letters = $"{(char)rom[ErrorLetters + (index * 2)]}{(char)rom[ErrorLetters + (index * 2) + 1]}";
        bool handled = Word(OnErrorLine) != 0 && Peek(InErrorHandler) == 0;
        return (code, $"?{letters} Error", handled);
    }

    /// <inheritdoc/>
    public void SetBasicStatement(int line, int textPointer)
    {
        Poke(CurrentLine, (byte)line);
        Poke((ushort)(CurrentLine + 1), (byte)(line >> 8));
        I8080Registers registers = _machine.Processor.Registers;
        registers.HL = (ushort)textPointer;
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As STKINI does: the stack starts below STKTOP with a zero word at its base, which FNDFOR stops at, the string
    ///   temporaries are freed and the user functions' state cleared; direct mode is marked.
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
    }

    // The ROM's BASIC addresses. STOP and END reach CONSTP, BREAK between statements too, and Control-C in INPUT and
    // LINE INPUT enters at STPEND; ENDCON ends a program that runs off its last line.
    private void AddBasic(AssemblyResult result) => _basicRom = BasicRom.From(
        result.Symbols,
        "READY",
        run: "ST_RUN",
        resume: "ST_CONT",
        [("CONSTP", "STOP"), ("STPEND", "STOP"), ("ENDCON", "ENDCON")]);

    private int Word(int address) => Peek((ushort)address) | (Peek((ushort)(address + 1)) << 8);
}
