// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  Tests MSX BASIC's variables and expressions, against what the SVI-728's own ROM evaluates in the same memory.
/// </summary>
[TestClass]
public class MsxBasicEvaluatorTests
{
    // The ROM's FRMEVL, where an error goes, its value and the value's type.
    private const ushort Evaluate = 0x4C64;
    private const ushort Error = 0x406F;
    private const ushort Type = 0xF663;
    private const ushort Accumulator = 0xF7F6;

    private const ushort Text = 0xD000;
    private const ushort Stack = 0xE000;
    private const ushort Return = 0xCFFF;

    private static readonly string[] s_expressions =
    [
        "1+2*3", "7/2", "1/3", ".1+.2", ".1+.2=.3", "2^10", "2^.5", "-2^2", "10\\3", "-10\\3", "10 MOD 3", "-10 MOD 3", "7.9\\2.9",
        "32767+1", "200*200", "-32768", "-32768-1", "1E10", "1E14", "123456789", "1/7*7", "1E-3", ".01", ".001", "1234567!",
        "A", "A1", "ALPHA", "AL%", "S!", "S", "B$", "B$+\"X\"", "LEN(B$)", "A*AL%", "S!*3", "S!/3", "UNSEEN", "UNSEEN$",
        "NOT 5", "5 AND 3", "5 OR 3", "5 XOR 3", "5 EQV 3", "5 IMP 3", "NOT 5.7", "-5.7 AND 255", "1=1", "1=2", "(1=1)+1", "3>2>1",
        "CINT(2.5)", "CINT(2.7)", "CINT(-2.7)", "CSNG(1/3)", "CSNG(2/3)", "CDBL(S!)", "INT(-2.5)", "INT(2.5)", "FIX(-2.5)",
        "ABS(-3)", "ABS(-3.5)", "SGN(-3)", "SQR(2)", "SQR(9)", "SIN(1)", "COS(1)", "TAN(1)", "ATN(1)*4", "EXP(1)", "LOG(10)",
        "VAL(\"12\")", "VAL(\"1.5E3\")", "VAL(\" -7X\")", "VAL(\"X\")", "VAL(\"&HFF\")", "VAL(\"\")", "VAL(\"1234567\")",
        "STR$(5)", "STR$(-5)", "STR$(1/3)", "CHR$(65)", "ASC(\"A\")", "ASC(\"\")", "LEFT$(B$,2)", "RIGHT$(B$,2)", "MID$(B$,2)",
        "MID$(B$,2,1)", "STRING$(3,65)", "STRING$(3,\"*\")", "INSTR(B$,\"L\")", "INSTR(4,B$,\"L\")", "INSTR(B$,\"Z\")", "SPACE$(3)",
        "HEX$(255)", "HEX$(-1)", "HEX$(65535)", "OCT$(8)", "BIN$(5)", "&HFF", "&HFFFF", "&O17", "&B1010", "&B1111111111111111",
        "PEEK(0)", "PEEK(&H4000)", "\"A\"<\"B\"", "\"AB\"=\"A\"", "1+\"A\"", "1/0", "1E60*1E60", "2+", "(2", "1.5%", "1!", "1#",
        "+5", "--5", "2*-3", "2^-1", "4^.5", "100000*100000", "99999999999999+1", "1234.5678", "0.1*3", "5=5=5", "1<=2", "1=<2", "1><2",
        "HEX$(1.7)", "HEX$(-1.7)", "HEX$(65536)", "HEX$(-32769)", "SPACE$(-1)", "SPACE$(2.7)", "SPACE$(256)", "STRING$(-1,65)", "SQR(-1)",
        "LOG(0)", "LOG(-1)", "0^-1",
        "EXP(200)", "SQR(2)*1=SQR(2)", "VAL(\"12\"+CHR$(13))", "VAL(\"12{{\")", "VAL(\"1,1E99\")", "VAL(\"&HFF,1\")", "VAL(\"&B101Z\")",
        "VAL(\"1E99\")", "VAL(\"12%\")", "VAL(\"1 2\")", "VAL(\"-1.5E2Z\")"
    ];

    /// <summary>
    ///  Expressions have the values the ROM gives them, written as it writes them.
    /// </summary>
    [TestMethod]
    public void ExpressionsAreTheRoms()
    {
        MsxMachine machine = Start();
        DelegateBasicMemory memory = new(address => machine.Bus.Peek((ushort)address), (address, value) => machine.Bus.Write((ushort)address, value));
        BasicVariables variables = new(BasicDialect.Msx, memory);
        Set(variables, "A", 1.25);
        Set(variables, "AL", -2.5);
        Set(variables, "AL%", 300);
        Set(variables, "S!", 1.23456);
        BasicVariable text = variables.Create("B$");
        variables.Write(text.Kind, text.ValueAddress, BasicValue.Of(Encoding.ASCII.GetBytes("HELLO")));

        BasicEvaluator evaluator = new(BasicDialect.Msx, memory);
        List<string> wrong = [];
        foreach (string expression in s_expressions)
        {
            string rom = Rom(machine, memory, expression);
            string here;
            try
            {
                BasicResult result = evaluator.Evaluate(expression);
                here = $"{Kind(result)} {evaluator.Format(result)}";
            }
            catch (FormatException)
            {
                here = "error";
            }

            if (here != rom && !Near(here, rom)) { wrong.Add($"{expression}: ROM {rom}, here {here}"); }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    // SQR and the others past arithmetic are the ROM's polynomials, whose last digits can be off.
    private static bool Near(string here, string rom) =>
        here.StartsWith("double ", StringComparison.Ordinal)
            && rom.StartsWith("double ", StringComparison.Ordinal)
            && double.Parse(rom[7..], CultureInfo.InvariantCulture) is var expected
            && Math.Abs(double.Parse(here[7..], CultureInfo.InvariantCulture) - expected) <= Math.Abs(expected) * 2E-13;

    private static string Kind(BasicResult result) =>
        result.Value.IsString ? "string" : result.Integer ? "integer" : result.Double ? "double" : "single";

    private static void Set(BasicVariables variables, string name, double value)
    {
        BasicVariable variable = variables.Create(name);
        variables.Write(variable.Kind, variable.ValueAddress, new(value));
    }

    // What the ROM makes of an expression: its type and value, as PRINT writes it.
    private static string Rom(MsxMachine machine, IBasicMemory memory, string expression)
    {
        byte[] line = [.. BasicDialect.Msx.Tokenize(expression), 0, 0, 0];
        for (int index = 0; index < line.Length; index++) { machine.Bus.Write((ushort)(Text + index), line[index]); }
        machine.Bus.Write(Stack, unchecked((byte)Return));
        machine.Bus.Write(Stack + 1, Return >> 8);

        // Strings the ROM makes start again from no temporary descriptors.
        BasicProgram.WriteWord(memory, 0xF678, 0xF67A);
        Z80Registers registers = machine.Processor.Registers;
        registers.HL = Text;
        registers.SP = Stack;
        registers.PC = Evaluate;
        machine.Processor.Registers = registers;
        for (int step = 0; step < 2_000_000; step++)
        {
            machine.StepInstruction();
            ushort pc = machine.Processor.Registers.PC;
            if (pc == Error) { return "error"; }
            if (pc != Return) { continue; }
            if (machine.Bus.Peek(machine.Processor.Registers.HL) != 0) { return "error"; }
            byte type = machine.Bus.Peek(Type);
            byte[] value = [.. Enumerable.Range(0, 8).Select(index => machine.Bus.Peek((ushort)(Accumulator + index)))];
            int word = value[2] | (value[3] << 8);
            return type switch
            {
                2 => $"integer {(short)word}",
                3 => $"string \"{String(machine, word)}\"",
                4 => $"single {MsxNumbers.Format(new BasicResult(new(Model100Numbers.Read(value.AsSpan(0, 4)))))}",
                _ => $"double {MsxNumbers.Format(new BasicResult(new(Model100Numbers.Read(value)), Double: true))}"
            };
        }

        throw new AssertFailedException($"{expression} did not return.");
    }

    private static string String(MsxMachine machine, int descriptor)
    {
        int length = machine.Bus.Peek((ushort)descriptor);
        int at = machine.Bus.Peek((ushort)(descriptor + 1)) | (machine.Bus.Peek((ushort)(descriptor + 2)) << 8);
        return string.Concat(Enumerable.Range(at, length).Select(address => (char)machine.Bus.Peek((ushort)address)));
    }

    private static MsxMachine Start()
    {
        MsxMachine machine = new(MsxMameTraces.LoadRomsOrSkip());
        machine.Reset();
        machine.Run(6UL * MsxTiming.ClockHertz);
        machine.StepInstruction();
        return machine;
    }
}
