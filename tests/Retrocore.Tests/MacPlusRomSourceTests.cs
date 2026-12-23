// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the Macintosh Plus's ROM, <c>PlusRom.asm</c>, which is being written from the
///  ROM's start on, and the debugger's use of it.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins what the source has so far, so no ROM is needed. With MAME's <c>macplus</c> set in
///   <c>RETROCORE_MAC_ROMS</c>, the build also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class MacPlusRomSourceTests
{
    // The length and SHA-256 of the part of revision 3, 342-0341-C and 342-0342-B interleaved, that the source has.
    private const int SourceLength = 0x1082;
    private const string SourceHash = "CA50F3F88DE6460BAE711F97A8BD443A598FD7A39CDCB03AAE5B9F516423F138";

    private const uint RomOrigin = 0x40_0000;

    private static string SourceFolder => Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh");

    /// <summary>
    ///  The source assembles without diagnostics to the ROM's first bytes.
    /// </summary>
    [TestMethod]
    public void SourceMatchesItsDigest()
    {
        AssemblyResult result = Assemble();
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.PlusRomBytes(result);
        bytes.Length.Should().Be(SourceLength);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(SourceHash);
    }

    /// <summary>
    ///  With the dump, the source compares byte for byte.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        ReadOnlySpan<byte> expected = MacRoms.LoadMachineOrSkip(MacModel.MacPlus).Bus.Rom;
        ReadOnlySpan<byte> actual = MacDebugTarget.PlusRomBytes(Assemble()).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The source beside the host maps the Macintosh Plus's and the 512K enhanced's running ROM when that starts with
    ///  the same bytes: the launch stops at the reset entry in <c>PlusRom.Start.asm</c>, the source's names evaluate,
    ///  and its lines take breakpoints. The ROM is the source's own build, so CI needs no dump.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">The launch's <c>model</c>.</param>
    [TestMethod]
    [DataRow("macplus", "")]
    [DataRow("mac512k", "512ke")]
    public void SourceMapsTheRom(string machine, string model)
    {
        string start = Path.GetFullPath(Path.Join(SourceFolder, "PlusRom.Start.asm"));
        AssemblyResult assembled = Assemble();
        string folder = RomFolder(MacDebugTarget.PlusRomBytes(assembled).Span);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["model"] = model,
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            // The entry's branch, and the first instruction of the reset's own code.
            string[] lines = File.ReadAllLines(start);
            int entry = Array.IndexOf(lines, "ResetEntry:") + 2;
            int code = Array.IndexOf(lines, "    move #INTERRUPTS_OFF,sr") + 1;
            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = start },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = code })
            });

            set["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Top(client).Should().Be((start, entry));
            client.Request("evaluate", new() { ["expression"] = "FindStartupDisk" })
                .String("result").Should().StartWith($"${assembled.Symbols["FindStartupDisk"]:X6}");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Top(client).Should().Be((start, code));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A ROM that differs from the source gets none of its names.
    /// </summary>
    [TestMethod]
    public void AnotherRomHasNoSource()
    {
        byte[] other = MacDebugTarget.PlusRomBytes(Assemble()).ToArray();
        other[^1] ^= 1;
        string folder = RomFolder(other);
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new() { ["machine"] = "macplus", ["romDirectory"] = folder });
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Resolve("Ticks").Should().Be(0x16A);
            Action resolve = () => debug.Resolve("FindStartupDisk");
            resolve.Should().Throw<FormatException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each routine that runs in a startup keeps the registers that the source says. Most run before there is a stack,
    ///  and so return through an address register, where the debugger's own check of <c>Keeps:</c>, which follows calls,
    ///  doesn't see them. Apple's ROM runs to its search for a startup disk; the source's own build, which needs no dump,
    ///  fails its checksum and draws the sad Macintosh.
    /// </summary>
    /// <param name="isApples">Whether the ROM is Apple's.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void RoutinesKeepWhatTheirSourceSays(bool isApples)
    {
        // Each routine and the address register it returns through, or 7 for the stack.
        Dictionary<string, int> routines = new()
        {
            ["ClearScreen"] = 6,
            ["ClockCommand"] = 5,
            ["SendClockByte"] = 6,
            ["ReceiveClockByte"] = 6,
            ["SoundBell"] = 6
        };

        AssemblyResult assembled = Assemble();
        byte[] rom = new byte[MacModel.MacPlus.RomSize];
        if (isApples)
        {
            MacRoms.LoadMachineOrSkip(MacModel.MacPlus).Bus.Rom.CopyTo(rom);
            routines.Add("TestPattern", 5);
            routines.Add("SetErrorVectors", 6);
            routines.Add("SetVectors", 7);
        }
        else
        {
            MacDebugTarget.PlusRomBytes(assembled).Span.CopyTo(rom);
            routines.Add("DrawIcon", 6);
            routines.Add("DrawFace", 6);
        }

        SourceMapModule module = new(assembled, MacMemoryArea.Rom);
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(module.Documentation),
            "",
            new DebugRegisters(M68000Isa.Description),
            name => module.TryResolve(name, out long value) ? value : null,
            0xFF_FFFF);

        Dictionary<uint, string> entries = routines.Keys.ToDictionary(name => (uint)assembled.Symbols[name]);
        uint end = (uint)assembled.Symbols[isApples ? "FindStartupDisk" : "ShowFailure::Count"];
        MacintoshMachine machine = new(MacModel.MacPlus, rom);
        HashSet<string> returned = [];
        List<(string Routine, uint Return, uint[] Before)> running = [];
        while (true)
        {
            machine.Step();
            if (!machine.Processor.IsInstructionBoundary) { continue; }
            uint address = machine.Processor.Registers.ProgramCounter;
            if (running.Count > 0 && running[^1].Return == address)
            {
                (string name, _, uint[] before) = running[^1];
                running.RemoveAt(running.Count - 1);
                returned.Add(name);
                uint[] after = Registers(machine);
                foreach (string register in contracts[(uint)assembled.Symbols[name]].Registers)
                {
                    // The stack pointer is past the return address again.
                    int index = (register[0] == 'A' ? 8 : 0) + register[1] - '0';
                    uint expected = before[index] + (index == 15 && routines[name] == 7 ? 4u : 0);
                    after[index].Should().Be(expected, $"{name} keeps {register}");
                }
            }

            if (address == end) { break; }
            machine.Clock.Should().BeLessThan(30 * MacintoshMachine.ClocksPerSecond, "the startup gets there");
            if (!entries.TryGetValue(address, out string? routine)) { continue; }
            uint[] registers = Registers(machine);
            uint through = registers[8 + routines[routine]];
            uint target = through;
            if (routines[routine] == 7)
            {
                target = BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[(int)through..]);
            }

            running.Add((routine, target, registers));
        }

        returned.Should().BeEquivalentTo(routines.Keys);
        running.Should().BeEmpty();
    }

    // D0 to D7 and A0 to A7.
    private static uint[] Registers(MacintoshMachine machine)
    {
        M68000Registers registers = machine.Processor.Registers;
        return
        [
            registers.D0, registers.D1, registers.D2, registers.D3, registers.D4, registers.D5, registers.D6, registers.D7,
            registers.A0, registers.A1, registers.A2, registers.A3, registers.A4, registers.A5, registers.A6,
            registers.SupervisorStackPointer
        ];
    }

    private static AssemblyResult Assemble() =>
        MacDebugTarget.AssemblePlusRom(Path.Join(SourceFolder, "PlusRom.asm"));

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }

    // Writes a ROM, or its first bytes with zeros after them, as the Macintosh Plus's two chips, which the 512K
    // enhanced's launch takes too. The caller deletes the folder.
    private static string RomFolder(ReadOnlySpan<byte> rom)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-plus-").FullName;
        byte[] high = new byte[MacModel.MacPlus.RomSize / 2], low = new byte[high.Length];
        for (int index = 0; index < rom.Length; index++)
        {
            (index % 2 == 0 ? high : low)[index / 2] = rom[index];
        }

        File.WriteAllBytes(Path.Join(folder, "342-0341-c.u6d"), high);
        File.WriteAllBytes(Path.Join(folder, "342-0342-b.u8d"), low);
        return folder;
    }
}
