// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's TI-99/4A console ROM source assembles to the console's ROM, and the debugger shows it where the machine
///  runs that ROM.
/// </summary>
[TestClass]
public sealed class Ti99RomSourceTests
{
    // Of MAME's 994a_rom_hb.u610 and 994a_rom_lb.u611, a byte of each in turn.
    private const string ConsoleHash = "599DA51E9E1968A806871D681F17B5ACBB617ACCF07191891265AEE44EBEC2B6";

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

    private static DebugInfo Modules(byte[] rom, out Ti99DebugTarget target)
    {
        target = new(new Ti99Machine(new Ti99Roms(rom, new byte[0x4800])));
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        return debug;
    }

    private static AssemblyResult Console() =>
        Ti99SdkModules.AssembleConsole(Path.Join(Inputs, Ti99SdkModules.ConsoleSource));
}
