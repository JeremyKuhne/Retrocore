// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Altair;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  IMSAI's Self-Contained System and BASICs on the IMSAI 8080, used from its terminal.
/// </summary>
/// <remarks>
///  <para>
///   The tests read z80pack's copies of the programs as Intel hex (<c>scs1.hex</c>, <c>basic4k.hex</c> and
///   <c>basic8k.hex</c>), and 9K BASIC (<c>basic9k.hex</c>), which is the 8K's source assembled with its <c>LARGE</c>
///   switch on, from <c>RETROCORE_IMSAI_ROMS</c>, by default the <c>imsai-roms</c> folder of the external test
///   data, and are inconclusive without them. IMSAI's programs are copyrighted, and never in the repository.
///  </para>
/// </remarks>
[TestClass]
public class ImsaiSoftwareTests
{
    private static readonly Dictionary<string, string> s_digests = new(StringComparer.Ordinal)
    {
        ["scs1.hex"] = "2E0BE936B57D2807D19E56559867424CFDF2ACB0C24BD0531045844DB9AA1C0D",
        ["basic4k.hex"] = "1B5486687DF4FCE42FDE2940211C8B888AA831AD9C136BE3CC41F25D54769924",
        ["basic8k.hex"] = "D59EFCD410E61F83C346BC61F1AA250FD2846F27A76322DCE1B2C045E7678C1A",
        ["basic9k.hex"] = "DF107324EEE4997E0939CB9D2DC68B8825E6A60F0F89E3CFBE7338EAD0BD6DA2"
    };

    /// <summary>
    ///  SCS-1's <c>DUMP</c> shows the first bytes of memory, which are its own.
    /// </summary>
    [TestMethod]
    public void SelfContainedSystemDumpsMemory()
    {
        ImsaiMachine machine = Start("scs1.hex", out StringBuilder output);
        output.Clear();
        Type(machine, "DUMP 0 F");
        IEnumerable<string> bytes = Enumerable.Range(0, 16).Select(address => $"{machine.Bus.Peek((ushort)address):X2}");
        string expected = string.Join(' ', bytes);
        output.ToString().Should().Contain(expected);
    }

    /// <summary>
    ///  Each BASIC calculates, and runs and lists a program, after the <c>NEW</c> its manual asks for.
    /// </summary>
    /// <param name="name">The BASIC's file.</param>
    [TestMethod]
    [DataRow("basic4k.hex")]
    [DataRow("basic8k.hex")]
    public void BasicRunsAProgram(string name)
    {
        ImsaiMachine machine = Start(name, out StringBuilder output);
        Type(machine, "NEW");
        output.Clear();
        Type(machine, "PRINT 2+2");
        Lines(output).Should().Contain("4");
        Type(machine, "10 FOR I=1 TO 3");
        Type(machine, "20 PRINT I*I");
        Type(machine, "30 NEXT I");
        output.Clear();
        Type(machine, "RUN");
        Lines(output).Should().ContainInOrder("1", "4", "9");
        output.Clear();
        Type(machine, "LIST");

        // 4K BASIC lists its line numbers with four digits.
        Lines(output).Select(line => line.TrimStart('0')).Should()
            .ContainInOrder("10 FOR I=1 TO 3", "20 PRINT I*I", "30 NEXT I");
    }

    /// <summary>
    ///  9K BASIC saves a program on the MIO's cassette and loads it back by the bits of its leader, and protects the 9
    ///  blocks it is in through the RAM 4A.
    /// </summary>
    [TestMethod]
    public void BasicUsesTheCassetteAndProtectsItself()
    {
        ImsaiMachine machine = Start(
            "basic9k.hex",
            out StringBuilder output,
            new() { UpperCase = true, Mio = ImsaiMioPlacement.Terminal, MemoryProtection = true });

        ImsaiCassette cassette = (machine.Bus.Mio ?? throw new InvalidOperationException("The MIO is missing.")).Cassette;
        byte first = machine.Bus.Peek(0x23FF);
        machine.Bus.Write(0x23FF, (byte)~first);
        machine.Bus.Peek(0x23FF).Should().Be(first, "BASIC protects its 9 KB");
        machine.Bus.Write(0xF000, 0x5A);
        machine.Bus.Peek(0xF000).Should().Be(0x5A);

        Type(machine, "NEW");
        Type(machine, "10 PRINT 6*7");
        Type(machine, "20 END");
        AltairTape tape = new();
        cassette.Record(tape, "SQUARE.tap");
        Type(machine, "CSAVE SQ");
        cassette.Moving.Should().BeFalse("nothing is written after the last record");
        tape.Bytes.Take(255).Should().OnlyContain(value => value == 0);
        tape.Bytes.Skip(255).Take(33).Should().Equal([0x3C, .. Enumerable.Repeat((byte)0xE6, 32)]);

        Type(machine, "NEW");
        output.Clear();
        Type(machine, "LIST");
        output.ToString().Should().NotContain("PRINT");
        cassette.Eject();
        cassette.Play(tape, "SQUARE.tap");
        cassette.Transport.Position.Should().Be(0);
        machine.Run(ImsaiTiming.ClockHertz);
        cassette.Transport.Position.Should().Be(0, "the tape waits for CLOAD");
        output.Clear();
        Type(machine, "CLOAD");
        output.ToString().Should().Contain("SQ");
        output.Clear();
        Type(machine, "RUN");
        Lines(output).Should().Contain("42");
    }

    private static ImsaiMachine Start(string name, out StringBuilder output, ImsaiConfiguration? configuration = null)
    {
        string? path = ImsaiTestFiles.Rom(name);
        if (path is null) { Assert.Inconclusive($"Set RETROCORE_IMSAI_ROMS to the folder with IMSAI's {name}."); }
        Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(path))).Should().Be(s_digests[name]);

        ImsaiMachine machine = new(configuration ?? new() { UpperCase = true });
        foreach (string record in File.ReadLines(path)) { Load(machine, record); }
        StringBuilder text = new();
        ISerialLine line = machine.Bus.Sio?.ChannelA
            ?? (ISerialLine?)machine.Bus.Mio
            ?? throw new InvalidOperationException("No board has the terminal.");

        Action<byte>? terminal = line.Transmitted;
        line.Transmitted = value =>
        {
            int code = value & 0x7F;
            if (code is '\n' or (>= 0x20 and < 0x7F)) { text.Append((char)code); }
            terminal?.Invoke(value);
        };

        machine.FrontPanel.Run();
        machine.Run(ImsaiTiming.ClockHertz);
        output = text;
        return machine;
    }

    // One Intel hex record: a count, an address, a type (0 is data), the bytes and a checksum.
    private static void Load(ImsaiMachine machine, string record)
    {
        if (!record.StartsWith(':') || record[7..9] != "00") { return; }
        int count = int.Parse(record[1..3], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        int address = int.Parse(record[3..7], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        byte[] bytes = Convert.FromHexString(record.AsSpan(9, count * 2));
        for (int index = 0; index < count; index++) { machine.Bus.Write((ushort)(address + index), bytes[index]); }
    }

    // Types a line, a key at a time as a person does, and gives the program two seconds to act on it.
    private static void Type(ImsaiMachine machine, string line)
    {
        foreach (char key in line + "\r")
        {
            machine.Terminal.Type((byte)key);
            machine.Run(ImsaiTiming.ClockHertz / 20);
        }

        machine.Run(2 * ImsaiTiming.ClockHertz);
    }

    private static string[] Lines(StringBuilder output) =>
        output.ToString().Split('\n', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
}
