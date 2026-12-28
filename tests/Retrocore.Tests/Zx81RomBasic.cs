// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Zx81;
using Touki.Text;

namespace Retrocore.Tests;

/// <summary>
///  Runs the routines of BASIC in the ZX81's ROM one at a time, to compare with them. The ROM is the SDK's, which
///  assembles to the same bytes as the dump.
/// </summary>
internal sealed class Zx81RomBasic
{
    // The SDK source's version for the ZX81's last ROM, the one that the model has.
    private const int Version = 3;

    // Free RAM, away from BASIC's, for the calls' stack, the address they return to, and code.
    private const ushort Stack = 0x7000;
    private const ushort Return = 0x6000;
    private const ushort Failed = 0x6001;
    private const ushort Code = 0x6010;

    private const byte Running = 0x80;
    private const byte IsNumber = 0x40;
    private const byte NoLeadingSpace = 0x01;

    private static readonly IReadOnlyDictionary<string, long> s_symbols =
        Zx81SdkModules.Assemble(Path.Join(Inputs, Zx81SdkModules.Source), Version).SymbolsWithHistoricalNames;

    /// <summary>
    ///  Creates a ZX81 with 16K and runs it until BASIC is ready.
    /// </summary>
    internal Zx81RomBasic()
    {
        Machine = new(Zx81Model.Zx81, Zx81SdkModules.Build(Inputs, Version), 16);
        for (int step = 0; step < 3_000_000; step++) { Machine.StepInstruction(); }
        Memory = new(
            address => Machine.Bus.Read((ushort)address),
            (address, value) => Machine.Bus.Write((ushort)address, value));
    }

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Zx81");

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Zx81Machine Machine { get; }

    /// <summary>
    ///  Gets its memory.
    /// </summary>
    internal DelegateBasicMemory Memory { get; }

    /// <summary>
    ///  Gets the last error's report, such as <c>2</c>.
    /// </summary>
    internal char Error { get; private set; }

    /// <summary>
    ///  Checks the syntax of a line, as when it is typed.
    /// </summary>
    /// <param name="line">The line's text, without the numbers' values.</param>
    /// <returns>The line with them, or <see langword="null"/> if it has an error.</returns>
    internal byte[]? Check(byte[] line)
    {
        int at = Type(line);
        if (Call("LINE_SCAN", running: false) is null) { return null; }

        // The calculator's stack starts after the line's end.
        int end = Word(Zx81BasicDialect.CalculatorStack) - 1;
        return Dialect.FromMachine(Bytes(at, end - at).AsSpan());
    }

    /// <summary>
    ///  Lists a line.
    /// </summary>
    /// <param name="line">The line's text.</param>
    /// <returns>The characters after the number, up to the line's end.</returns>
    internal string List(byte[] line)
    {
        int at = Type(line);
        return Call("COPY_LINE", running: false, (ushort)at)
            ?? throw new AssertFailedException($"LIST failed with error {Error}.");
    }

    /// <summary>
    ///  Evaluates an expression, which leaves its value on the calculator's stack.
    /// </summary>
    /// <param name="expression">The expression's text.</param>
    /// <returns>
    ///  The value, or <see langword="null"/> after an error, whose report is then in <see cref="Error"/>.
    /// </returns>
    internal BasicValue? Evaluate(byte[] expression)
    {
        int at = Type(expression);
        BasicProgram.WriteWord(Memory, Zx81BasicDialect.TextPointer, at);
        if (Call("SCANNING", running: true, prints: true) is null) { return null; }
        if (Dialect.FromMachine(Memory.Read(Word(Zx81BasicDialect.TextPointer))) != SinclairBasicDialect.Enter)
        {
            Error = 'C';
            return null;
        }

        byte[] value = Bytes(Word(Zx81BasicDialect.CalculatorTop) - SpectrumNumber.Size, SpectrumNumber.Size);
        return (Memory.Read(Zx81BasicDialect.Flags) & IsNumber) != 0
            ? new BasicValue(SpectrumNumber.Read(value).Value)
            : BasicValue.Of(Dialect.FromMachineText(Bytes(value[1] | (value[2] << 8), value[3] | (value[4] << 8))));
    }

    /// <summary>
    ///  Has the calculator work out something of two numbers.
    /// </summary>
    /// <param name="operation">The calculator's operation.</param>
    /// <param name="left">The first number's five bytes.</param>
    /// <param name="right">The second number's five bytes, which are the only ones of a function.</param>
    /// <returns>The result's bytes, or <see langword="null"/> after an error.</returns>
    internal byte[]? Calculate(byte operation, byte[] left, byte[] right)
    {
        const byte End = 0x34;
        Dialect.Clear(Memory);
        Push(left);
        Push(right);
        byte[] code = [0xEF, operation, End, 0xC9];
        for (int index = 0; index < code.Length; index++) { Memory.Write(Code + index, code[index]); }
        return Run(Code, running: true) is null
            ? null
            : Bytes(Word(Zx81BasicDialect.CalculatorTop) - SpectrumNumber.Size, SpectrumNumber.Size);
    }

    /// <summary>
    ///  Prints a number.
    /// </summary>
    /// <param name="number">Its five bytes.</param>
    /// <returns>What <c>PRINT</c> writes.</returns>
    internal string Print(byte[] number)
    {
        Dialect.Clear(Memory);
        Push(number);
        return Call("PRINT_FP", running: true) ?? throw new AssertFailedException("PRINT failed.");
    }

    private static Zx81BasicDialect Dialect => Zx81BasicDialect.Instance;

    private void Push(byte[] number)
    {
        int top = Word(Zx81BasicDialect.CalculatorTop);
        for (int index = 0; index < number.Length; index++) { Memory.Write(top + index, number[index]); }
        BasicProgram.WriteWord(Memory, Zx81BasicDialect.CalculatorTop, top + number.Length);
    }

    // Puts a line where one is typed, and gives its address.
    private int Type(byte[] line)
    {
        int at = Word(Zx81BasicDialect.EditLine);
        byte[] whole = Dialect.ToMachine([.. line, SinclairBasicDialect.Enter]);
        for (int index = 0; index < whole.Length; index++) { Memory.Write(at + index, whole[index]); }
        BasicProgram.WriteWord(Memory, Zx81BasicDialect.CalculatorStack, at + whole.Length);
        BasicProgram.WriteWord(Memory, Zx81BasicDialect.CalculatorTop, at + whole.Length);
        return at;
    }

    private string? Call(string routine, bool running, ushort line = 0, bool prints = false) =>
        Run((ushort)s_symbols[routine], running, line, prints);

    // Calls a routine in FAST, without a picture, with HL = a line, and gives the characters that it prints, or null after an error. STR$
    // prints too, into the workspace, so an expression's printing goes on.
    private string? Run(ushort routine, bool running, ushort line = 0, bool prints = false)
    {
        const ushort DisplayFlags = 0x403B;
        const ushort CalculatorMemory = 0x401F;
        const ushort CalculatorCells = 0x405D;
        const byte Slow = 0xC0;
        using ValueStringBuilder printed = new(stackalloc char[256]);
        BasicProgram.WriteWord(Memory, Stack, Failed);
        BasicProgram.WriteWord(Memory, Stack - 2, Return);
        BasicProgram.WriteWord(Memory, Zx81BasicDialect.ErrorStack, Stack);
        BasicProgram.WriteWord(Memory, CalculatorMemory, CalculatorCells);
        Memory.Write(Zx81BasicDialect.ErrorNumber, 0xFF);
        Memory.Write(Zx81BasicDialect.Flags, running ? Running : (byte)0);
        Memory.Write(DisplayFlags, (byte)(Memory.Read(DisplayFlags) & ~Slow));
        Machine.Bus.Out(0x00FD, 0);
        Machine.Processor.Registers = Machine.Processor.Registers with
        {
            PC = routine,
            SP = Stack - 2,
            HL = line,
            IY = Zx81BasicDialect.ErrorNumber,
            Iff1 = false,
            Iff2 = false
        };

        for (int step = 0; step < 5_000_000; step++)
        {
            Z80Registers registers = Machine.Processor.Registers;
            if (registers.PC == Return) { return printed.ToString(); }
            if (registers.PC == Failed)
            {
                Error = "0123456789ABCDEF"[(Memory.Read(Zx81BasicDialect.ErrorNumber) + 1) & 0x0F];
                return null;
            }

            // A character isn't put on the screen, which would be full soon. The flag for a space before a word is kept.
            if (!prints && (registers.PC == s_symbols["PRINT_CH"] || registers.PC == s_symbols["PRINT_SP"]))
            {
                byte value = Dialect.FromMachine(registers.A);
                if (value != SinclairBasicDialect.Enter) { printed.Append((char)value); }
                if (registers.PC == s_symbols["PRINT_CH"])
                {
                    byte flags = Memory.Read(Zx81BasicDialect.Flags);
                    Memory.Write(Zx81BasicDialect.Flags, (byte)(flags & ~NoLeadingSpace));
                }

                Machine.Processor.Registers = registers with
                {
                    PC = (ushort)Word(registers.SP),
                    SP = (ushort)(registers.SP + 2)
                };

                continue;
            }

            Machine.StepInstruction();
        }

        throw new AssertFailedException($"${routine:X4} did not return.");
    }

    private int Word(int address) => BasicProgram.Word(Memory, address);

    private byte[] Bytes(int address, int length) =>
        [.. Enumerable.Range(address, length).Select(at => Memory.Read(at))];
}
