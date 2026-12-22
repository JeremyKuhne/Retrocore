// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's TI-99/4A ROM sources assemble to the console's ROM and the RS232 card's, and the debugger shows them
///  where the machine runs those ROMs.
/// </summary>
[TestClass]
public sealed class Ti99RomSourceTests
{
    // Of MAME's 994a_rom_hb.u610 and 994a_rom_lb.u611, a byte of each in turn.
    private const string ConsoleHash = "599DA51E9E1968A806871D681F17B5ACBB617ACCF07191891265AEE44EBEC2B6";

    // Of MAME's rs232pio_dsr.u1.
    private const string Rs232Hash = "3305ABAD8D39F44F02FADD771C08C51B505A526657CD07BC5DD0D1398319E1C7";

    // Of MAME's 994a_grom0.u500.
    private const string MonitorHash = "55A65EBBB33F7F3B41D14C97C807F8706A2BB21470D28CC9C6E00EE2531872B5";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99");

    /// <summary>
    ///  The source assembles to the ROM's 8K.
    /// </summary>
    [TestMethod]
    public void ConsoleSourceMatchesTheRom()
    {
        ReadOnlySpan<byte> rom = Console().Sections[0].Bytes.Span;
        rom.Length.Should().Be(Ti99Bus.RomSize);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(ConsoleHash);
    }

    /// <summary>
    ///  The debugger adds the source for the ROM it assembles to, and not for another, and names the code the console
    ///  starts in.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheSource()
    {
        AssemblyResult console = Console();
        byte[] rom = console.Sections[0].Bytes.ToArray();
        DebugInfo debug = Modules(rom, out Ti99DebugTarget target);
        using (target)
        {
            debug.Modules.Should().ContainSingle();
            debug.Modules[0].Position(target, (uint)console.Symbols["PowerUp"]).Should().NotBeNull();
            debug.Modules[0].Position(target, 0xA000).Should().BeNull("the source is the ROM's only");
        }

        rom[^1] ^= 0xFF;
        debug = Modules(rom, out target);
        using (target) { debug.Modules.Should().BeEmpty("the ROM isn't the one the source assembles to"); }
    }

    /// <summary>
    ///  The RS232 card's source assembles to its ROM's 4K.
    /// </summary>
    [TestMethod]
    public void Rs232SourceMatchesTheRom()
    {
        ReadOnlySpan<byte> rom = Rs232().Sections[0].Bytes.Span;
        rom.Length.Should().Be(Ti99Rs232Card.DsrRomSize);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(Rs232Hash);
    }

    /// <summary>
    ///  The debugger adds the card's source for a card with that ROM, and finds a place in it only while the card is
    ///  the one paged in.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheCardsSource()
    {
        AssemblyResult source = Rs232();
        uint save = (uint)source.Symbols["Save"];
        byte[] rom = source.Sections[0].Bytes.ToArray();
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        Ti99Rs232Card card = new(rom);
        Ti99ExpansionBox box = new(new Ti99DiskController(new byte[0x2000]), card);
        machine.Attach(box);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle("the console's ROM isn't the one its source assembles to");

        debug.Modules[0].Position(target, save).Should().BeNull("no card is paged in");
        box.WriteCru(0x1100 >> 1, value: true);
        debug.Modules[0].Position(target, save).Should().BeNull("the disk controller is paged in");
        box.WriteCru(0x1100 >> 1, value: false);
        box.WriteCru(Ti99Rs232Card.FirstCruBase >> 1, value: true);
        debug.Modules[0].Position(target, save).Should().NotBeNull();
        IMemoryInspection memory = machine;
        memory.ReadArea(save).Should().Be(Ti99MemoryArea.Rs232Dsr);
        memory.KindOf(Ti99MemoryArea.Rs232Dsr).Should().Be(MemoryKind.Rom);

        rom[^1] ^= 0xFF;
        debug = new();
        Ti99SdkModules.AddRs232(debug, Inputs, rom);
        debug.Modules.Should().BeEmpty("the ROM isn't the one the source assembles to");
    }

    /// <summary>
    ///  The first GROM's source, in GPL, assembles to its 6K.
    /// </summary>
    [TestMethod]
    public void MonitorSourceMatchesTheGrom()
    {
        AssemblyResult monitor = Ti99SdkModules.AssembleMonitor(Path.Join(Inputs, Ti99SdkModules.MonitorSource));
        ReadOnlySpan<byte> grom = monitor.Sections[0].Bytes.Span;
        grom.Length.Should().Be(Ti99SdkModules.GromSize);
        Convert.ToHexString(SHA256.HashData(grom)).Should().Be(MonitorHash);
    }

    private static DebugInfo Modules(byte[] rom, out Ti99DebugTarget target)
    {
        target = new(new Ti99Machine(new Ti99Roms(rom, new byte[0x4800])));
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        return debug;
    }

    private static AssemblyResult Rs232() =>
        Ti99SdkModules.AssembleRs232(Path.Join(Inputs, Ti99SdkModules.Rs232Source));

    private static AssemblyResult Console() =>
        Ti99SdkModules.AssembleConsole(Path.Join(Inputs, Ti99SdkModules.ConsoleSource));
}
