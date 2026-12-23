// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Imsai;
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
///   <c>basic8k.hex</c>) from <c>RETROCORE_IMSAI_ROMS</c>, by default the <c>imsai-roms</c> folder of the external test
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
        ["basic8k.hex"] = "D59EFCD410E61F83C346BC61F1AA250FD2846F27A76322DCE1B2C045E7678C1A"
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

    private static ImsaiMachine Start(string name, out StringBuilder output)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_IMSAI_ROMS") is { Length: > 0 } configured
            ? configured
            : Path.Join(ExternalTestData.Root, "imsai-roms");

        string path = Path.Join(directory, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"IMSAI's program ({path}) is missing."); }
        Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(path))).Should().Be(s_digests[name]);

        // 8K BASIC sizes memory from the RAM it finds, and needs some past the program that is not RAM.
        ImsaiMachine machine = new(new ImsaiConfiguration { RamKilobytes = 48, UpperCase = true });
        foreach (string record in File.ReadLines(path)) { Load(machine, record); }
        StringBuilder text = new();
        Action<byte>? terminal = machine.Bus.Sio.ChannelA.Transmitted;
        machine.Bus.Sio.ChannelA.Transmitted = value =>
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
