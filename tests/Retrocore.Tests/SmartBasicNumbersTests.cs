// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  SmartBASIC's number conversions read and write numbers as the program's own STRING_TO_FLOAT and FLOAT_TO_STRING
///  do, run on a Z80 from the SDK's build of SmartBASIC.
/// </summary>
[TestClass]
public sealed class SmartBasicNumbersTests
{
    private const ushort Return = 0x0000;
    private const ushort Text = 0xE000;
    private const ushort Stack = 0xF000;

    private static readonly Lazy<(byte[] Memory, IReadOnlyDictionary<string, long> Symbols)> s_program = new(() =>
    {
        string source = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco", ColecoSdkModules.SmartBasicSource);
        Retrocore.Assembler.AssemblyResult result = ColecoSdkModules.AssembleSmartBasic(source);
        byte[] memory = new byte[0x10000];
        result.Sections[0].Bytes.Span.CopyTo(memory.AsSpan(ColecoSdkModules.SmartBasicOrigin));
        return (memory, result.Symbols);
    });

    /// <summary>
    ///  The power table is the program's, from POWERS_OF_TEN to FLOAT_TEN's last entry.
    /// </summary>
    [TestMethod]
    public void PowersOfTenAreTheProgramsTable()
    {
        int start = Symbol("POWERS_OF_TEN");
        Symbol("FLOAT_TO_STRING").Should().Be(start + SmartBasicNumbers.PowersOfTen.Length);
        s_program.Value.Memory.AsSpan(start, SmartBasicNumbers.PowersOfTen.Length).ToArray()
            .Should().Equal(SmartBasicNumbers.PowersOfTen.ToArray());
    }

    /// <summary>
    ///  Numbers read as STRING_TO_FLOAT reads them: the same five bytes and the same characters taken, or both too
    ///  big.
    /// </summary>
    [TestMethod]
    public void NumbersReadAsTheProgramReadsThem()
    {
        foreach (string text in Samples())
        {
            byte[] bytes = [.. text.Select(c => (byte)c), 0];
            int index = 0;
            byte[] value = new byte[SmartBasicNumbers.Size];
            bool parsed = false;
            bool overflow = false;
            try
            {
                parsed = SmartBasicNumbers.Parse(bytes, ref index, value);
            }
            catch (OverflowException)
            {
                overflow = true;
            }

            // The program returns with carry for a number too big, and stops at its Overflow error otherwise.
            Z80Processor<Z80TestBus> cpu = Call("STRING_TO_FLOAT", bytes, out Z80TestBus bus);
            bool stopped = cpu.Registers.PC != Return;
            overflow.Should().Be(stopped, text);
            parsed.Should().Be(!stopped && (cpu.Registers.F & 1) == 0, text);
            if (!parsed) { continue; }
            (cpu.Registers.DE - Text).Should().Be(index, text);
            byte[] fac = bus.Memory.AsSpan(Symbol("FAC"), SmartBasicNumbers.Size).ToArray();
            if (fac[4] == 0)
            {
                value[4].Should().Be(0, text);
            }
            else
            {
                value.Should().Equal(fac, text);
            }
        }
    }

    /// <summary>
    ///  Numbers write as FLOAT_TO_STRING writes them.
    /// </summary>
    [TestMethod]
    public void NumbersWriteAsTheProgramWritesThem()
    {
        foreach (string text in Samples())
        {
            byte[] bytes = [.. text.Select(c => (byte)c), 0];
            int index = 0;
            byte[] value = new byte[SmartBasicNumbers.Size];
            try
            {
                if (!SmartBasicNumbers.Parse(bytes, ref index, value)) { continue; }
            }
            catch (OverflowException)
            {
                continue;
            }

            Z80TestBus bus = new();
            s_program.Value.Memory.CopyTo(bus.Memory, 0);
            value.CopyTo(bus.Memory, Symbol("FAC"));
            Z80Processor<Z80TestBus> cpu = Run(bus, "FLOAT_TO_STRING", 0);
            int buffer = Symbol("FUNCTION_TABLE") + 1;
            int length = bus.Memory[buffer];
            string expected = new([.. bus.Memory.AsSpan(buffer + 1, length).ToArray().Select(b => (char)b)]);
            SmartBasicNumbers.Format(value).Should().Be(expected, text);
        }
    }

    /// <summary>
    ///  The source form of each number the samples read as reads back to the same five bytes.
    /// </summary>
    [TestMethod]
    public void ExactFormReadsBack()
    {
        int checkedCount = 0;
        foreach (string text in Samples())
        {
            byte[] bytes = [.. text.Select(c => (byte)c), 0];
            int index = 0;
            byte[] value = new byte[SmartBasicNumbers.Size];
            try
            {
                if (!SmartBasicNumbers.Parse(bytes, ref index, value)) { continue; }
            }
            catch (OverflowException)
            {
                continue;
            }

            string exact = SmartBasicNumbers.FormatExact(value);
            byte[] again = [.. exact.Select(c => (byte)c), 0];
            int at = 0;
            byte[] read = new byte[SmartBasicNumbers.Size];
            SmartBasicNumbers.Parse(again, ref at, read).Should().BeTrue(exact);
            at.Should().Be(exact.Length, exact);
            if (value[4] == 0)
            {
                // Zero is its exponent alone; STRING_TO_FLOAT leaves the mantissa as it was.
                read[4].Should().Be(0, $"{text} as {exact}");
            }
            else
            {
                read.Should().Equal(value, $"{text} as {exact}");
            }

            checkedCount++;
        }

        checkedCount.Should().BeGreaterThan(1000);
    }

    // Typed numbers, and random ones across the range.
    private static IEnumerable<string> Samples()
    {
        string[] fixedSamples =
        [
            "0", "1", "9", "10", "0.1", ".5", ".25", "1E10", "1.5E-5", "123456789", "1234567890", "3.14159265", "32767",
            "32768", "65535", "65536", "1E-38", "1E38", "1E39", "2.5", "1E2", "0001", ".0001", "1E+3", "12345.6789",
            "99999999999", "1.23456789", "1E-39", "1E-45", "1E-49", "1E-50", "1E-130", "1E129", "1E130", "0E50",
            "1..2", "1.2.3", "5E", "5E+", "-7", "+3", "1e5", ".", "", "1E-1", "0.01", "0.001", "123456789012345678901234",
            "1.7E38", "1.8E38", "999999999", "999999999.5", "9.99999999E37", "4294967296", "0.000000001",
        ];

        foreach (string sample in fixedSamples) { yield return sample; }
        Random random = new(1983);
        for (int count = 0; count < 1500; count++)
        {
            double mantissa = random.NextDouble() * 10;
            int exponent = random.Next(-45, 40);
            int digits = random.Next(1, 14);
            string text = mantissa.ToString("F" + digits.ToString(CultureInfo.InvariantCulture), CultureInfo.InvariantCulture);
            yield return random.Next(3) switch
            {
                0 => text,
                1 => text + "E" + exponent.ToString(CultureInfo.InvariantCulture),
                _ => random.Next(0, 100000).ToString(CultureInfo.InvariantCulture),
            };
        }
    }

    private static int Symbol(string name) => (int)s_program.Value.Symbols[name];

    // Calls a routine with DE at the text.
    private static Z80Processor<Z80TestBus> Call(string routine, byte[] text, out Z80TestBus bus)
    {
        bus = new();
        s_program.Value.Memory.CopyTo(bus.Memory, 0);
        text.CopyTo(bus.Memory, Text);
        return Run(bus, routine, Text);
    }

    // Runs a routine until it returns.
    private static Z80Processor<Z80TestBus> Run(Z80TestBus bus, string routine, ushort de)
    {
        bus.Memory[Return] = 0x76;
        bus.Memory[Stack] = (byte)Return;
        bus.Memory[Stack + 1] = Return >> 8;
        Z80Processor<Z80TestBus> cpu = new(bus);
        Z80Registers registers = cpu.Registers;
        registers.PC = (ushort)Symbol(routine);
        registers.SP = Stack;
        registers.DE = de;
        cpu.Registers = registers;
        int overflow = Symbol("OVERFLOW_ERROR");
        for (int steps = 0; cpu.Registers.PC != Return && cpu.Registers.PC != overflow; steps++)
        {
            steps.Should().BeLessThan(200_000, routine);
            cpu.StepInstruction();
        }

        return cpu;
    }
}
