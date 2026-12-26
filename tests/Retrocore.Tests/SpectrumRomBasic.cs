// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;
using Touki.Text;

namespace Retrocore.Tests;

/// <summary>
///  Runs the routines of BASIC in the 48K Spectrum's ROM one at a time, to compare with them. Its symbols are the SDK
///  source's, which assembles to the same bytes as the dump.
/// </summary>
internal sealed class SpectrumRomBasic
{
    // Free RAM, away from BASIC's, for the calls' stack, the address they return to, and code.
    private const ushort Stack = 0xE000;
    private const ushort Return = 0xD000;
    private const ushort Failed = 0xD001;
    private const ushort Code = 0xD010;

    // The printer's buffer, for what printing calls: the ROM moves the channel's address with BASIC's memory if it is
    // above that.
    private const ushort Output = 0x5B00;
    private const ushort Channel = 0x5B40;

    private const ushort ErrorNumber = 0x5C3A;
    private const ushort Flags = 0x5C3B;
    private const ushort CurrentChannel = 0x5C51;
    private const byte Running = 0x80;

    // The 48K's first token, RND.
    private const byte FirstWord = 0xA5;

    private static readonly IReadOnlyDictionary<string, long> s_symbols =
        SpectrumSdkModules.Assemble(Path.Join(AppContext.BaseDirectory, "Inputs", "Spectrum", SpectrumSdkModules.Source))
            .SymbolsWithHistoricalNames;

    /// <summary>
    ///  Creates a 48K and runs it until BASIC is ready.
    /// </summary>
    internal SpectrumRomBasic()
    {
        Machine = new(SpectrumModel.Spectrum48K, SpectrumMameTraces.LoadRoms());
        Machine.Run(3UL * (ulong)Machine.Bus.Ula.Timing.ClockHertz);
        Memory = new(
            address => Machine.Bus.Read((ushort)address),
            (address, value) => Machine.Bus.Write((ushort)address, value));

        OpenChannel();
    }

    // Printing goes to a channel that shows nothing, so that a screen doesn't fill up. It spells out the words, and keeps
    // the flag for a space before one, as the screen's does.
    private void OpenChannel()
    {
        int words = (int)s_symbols["PO_TOKENS"];
        byte[] output =
        [
            0xFE, FirstWord, // CP RND
            0x38, 0x05, // JR C,Character
            0xD6, FirstWord, // SUB RND
            0xC3, (byte)words, (byte)(words >> 8), // JP PO_TOKENS
            0x21, unchecked((byte)Flags), Flags >> 8, // Character: LD HL,Flags
            0xCB, 0x86, // RES 0,[HL]
            0xFE, 0x20, // CP ' '
            0xC0, // RET NZ
            0xCB, 0xC6, // SET 0,[HL]
            0xC9 // RET
        ];

        for (int index = 0; index < output.Length; index++) { Memory.Write(Output + index, output[index]); }
        BasicProgram.WriteWord(Memory, Channel, Output);
        BasicProgram.WriteWord(Memory, CurrentChannel, Channel);
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal SpectrumMachine Machine { get; }

    /// <summary>
    ///  Gets its memory.
    /// </summary>
    internal DelegateBasicMemory Memory { get; }

    /// <summary>
    ///  Checks the syntax of a line, as when it is typed.
    /// </summary>
    /// <param name="line">The line's tokens, without the numbers' values.</param>
    /// <returns>The line with them, or <see langword="null"/> if it has an error.</returns>
    internal byte[]? Check(byte[] line)
    {
        int at = Type(line);
        if (Call("LINE_SCAN", running: false) is null || Memory.Read(ErrorNumber) != 0xFF) { return null; }

        // The workspace starts after the line's ENTER and end mark.
        int end = Word(SpectrumBasicDialect.Workspace) - 2;
        return Bytes(at, end - at);
    }

    /// <summary>
    ///  Lists a line.
    /// </summary>
    /// <param name="line">The line's bytes.</param>
    /// <returns>The characters after the number, up to ENTER.</returns>
    internal string List(byte[] line)
    {
        int at = Type(line);

        // Neither the cursor nor an error's mark is in the line.
        BasicProgram.WriteWord(Memory, 0x5C5B, 0);
        BasicProgram.WriteWord(Memory, 0x5C5F, 0);
        return Call("OUT_LINE2", running: false, registers => registers with { HL = (ushort)at, DE = 0 })
            ?? throw new AssertFailedException($"LIST failed with error {Error}.");
    }

    /// <summary>
    ///  Evaluates an expression, which leaves its value on the calculator's stack.
    /// </summary>
    /// <param name="expression">The expression's bytes.</param>
    /// <returns>
    ///  The value, or <see langword="null"/> after an error, whose code is then in <see cref="Error"/>.
    /// </returns>
    internal BasicValue? Evaluate(byte[] expression)
    {
        int at = Type(expression);
        BasicProgram.WriteWord(Memory, 0x5C5D, at);
        if (Call("SCANNING", running: true) is null) { return null; }
        if (Memory.Read(Word(0x5C5D)) != SpectrumBasicDialect.Enter)
        {
            Error = 0x0B;
            return null;
        }

        byte[] value = Bytes(Word(SpectrumBasicDialect.CalculatorTop) - 5, 5);
        return (Memory.Read(Flags) & 0x40) != 0
            ? new BasicValue(SpectrumNumber.Read(value).Value)
            : BasicValue.Of(Bytes(value[1] | (value[2] << 8), value[3] | (value[4] << 8)));
    }

    /// <summary>
    ///  Gets the code of the last error, as <c>ERR_NR</c> has it.
    /// </summary>
    internal int Error { get; private set; }

    /// <summary>
    ///  Has the calculator work out something of two numbers.
    /// </summary>
    /// <param name="operation">The calculator's operation.</param>
    /// <param name="left">The first number's five bytes.</param>
    /// <param name="right">The second number's five bytes, which are the only ones of a function.</param>
    /// <returns>The result's bytes, or <see langword="null"/> after an error.</returns>
    internal byte[]? Calculate(byte operation, byte[] left, byte[] right)
    {
        const byte End = 0x38;
        Instance().Clear(Memory);
        Push(left);
        Push(right);
        byte[] code = [0xEF, operation, End, 0xC9];
        for (int index = 0; index < code.Length; index++) { Memory.Write(Code + index, code[index]); }
        return Run(Code, running: true) is null ? null : Bytes(Word(SpectrumBasicDialect.CalculatorTop) - 5, 5);
    }

    /// <summary>
    ///  Prints a number.
    /// </summary>
    /// <param name="number">Its five bytes.</param>
    /// <returns>What <c>PRINT</c> writes.</returns>
    internal string Print(byte[] number)
    {
        Instance().Clear(Memory);
        Push(number);
        return Call("PRINT_FP", running: true) ?? throw new AssertFailedException("PRINT failed.");
    }

    private static SpectrumBasicDialect Instance() => SpectrumBasicDialect.Instance;

    private void Push(byte[] number)
    {
        int top = Word(SpectrumBasicDialect.CalculatorTop);
        for (int index = 0; index < number.Length; index++) { Memory.Write(top + index, number[index]); }
        BasicProgram.WriteWord(Memory, SpectrumBasicDialect.CalculatorTop, top + number.Length);
    }

    // Puts a line where one is typed, and gives its address.
    private int Type(byte[] line)
    {
        int at = Word(SpectrumBasicDialect.EditLine);
        byte[] whole = [.. line, SpectrumBasicDialect.Enter, SpectrumBasicDialect.VariablesEnd];
        for (int index = 0; index < whole.Length; index++) { Memory.Write(at + index, whole[index]); }
        foreach (int pointer in (ReadOnlySpan<int>)
            [SpectrumBasicDialect.Workspace, SpectrumBasicDialect.CalculatorStack, SpectrumBasicDialect.CalculatorTop])
        {
            BasicProgram.WriteWord(Memory, pointer, at + whole.Length);
        }

        return at;
    }

    private string? Call(string routine, bool running, Func<Z80Registers, Z80Registers>? change = null) =>
        Run((ushort)s_symbols[routine], running, change);

    // Calls a routine with interrupts off, and gives the characters that it prints, or null after an error.
    private string? Run(ushort routine, bool running, Func<Z80Registers, Z80Registers>? change = null)
    {
        using ValueStringBuilder printed = new(stackalloc char[256]);
        BasicProgram.WriteWord(Memory, Stack, Failed);
        BasicProgram.WriteWord(Memory, Stack - 2, Return);
        BasicProgram.WriteWord(Memory, SpectrumBasicDialect.ErrorStack, Stack);
        Memory.Write(ErrorNumber, 0xFF);
        byte flags = Memory.Read(Flags);
        Memory.Write(Flags, (byte)(running ? flags | Running : flags & ~Running));
        while (!Machine.Processor.IsInstructionBoundary) { Machine.StepCycle(); }
        Z80Registers registers = Machine.Processor.Registers with
        {
            PC = routine,
            SP = Stack - 2,
            IY = ErrorNumber,
            Iff1 = false,
            Iff2 = false
        };

        Machine.Processor.Registers = change is null ? registers : change(registers);
        for (int step = 0; step < 5_000_000; step++)
        {
            ushort pc = Machine.Processor.Registers.PC;
            if (pc == Return) { return printed.ToString(); }
            if (pc == Failed)
            {
                Error = Memory.Read(ErrorNumber);
                return null;
            }

            // A token goes through here again, letter by letter.
            if (pc == s_symbols["PRINT_A_2"] && Machine.Processor.Registers.A < FirstWord)
            {
                printed.Append((char)Machine.Processor.Registers.A);
            }

            do
            {
                Machine.StepCycle();
            }
            while (!Machine.Processor.IsInstructionBoundary);
        }

        throw new AssertFailedException($"${routine:X4} did not return.");
    }

    private int Word(int address) => BasicProgram.Word(Memory, address);

    private byte[] Bytes(int address, int length) =>
        [.. Enumerable.Range(address, length).Select(at => Memory.Read(at))];
}
