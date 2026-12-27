// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Hosting;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of MSX-DOS2 assembles to the first three banks of the FS-A1ST's disk ROM, and the debugger shows each
///  bank's lines only where that bank is.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_MSX_ROMS</c> (<see cref="MsxMameTraces"/>); the test that compares it is inconclusive
///   without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class MsxDos2SourceTests
{
    private const int BankSize = 0x4000;
    private const int Length = 3 * BankSize;

    // Where the ROM is in a1stfirm.rom.
    private const int DiskRom = 0x6_0000;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Msx");

    private static byte[] Assemble() =>
        MsxSdkModules.AssembleDos2(Path.Join(Inputs, MsxSdkModules.Dos2Source)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  The source assembles to the ROM's 48K.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        byte[] rom = Assemble();
        rom.Should().HaveCount(Length);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(
            "2CBBDCBF6D21BF8AF5F159B9AE2AB80C1BEA45C4D491F363051315C92C47A9D5");
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, "fsa1st", "a1stfirm.rom");
        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's fsa1st set unzipped.");
        }

        ReadOnlySpan<byte> dump = File.ReadAllBytes(path).AsSpan(DiskRom, Length);
        Assemble().AsSpan().CommonPrefixLength(dump).Should().Be(Length, "the source is the ROM's");
    }

    /// <summary>
    ///  The debugger's modules are the three banks, and MSX-DOS 1's from its own source. Each has its lines and names where
    ///  its bank shows at <c>$4000</c>, also for a routine that all of them have; the kernel's are where it runs, at
    ///  <c>$0000</c>; and another ROM has none.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheBankThatIsThere()
    {
        string diskRom = Path.Join(Inputs, MsxSdkModules.DiskSource);
        byte[] rom = [.. Assemble(), .. MsxSdkModules.AssembleDiskRom(diskRom, MsxModel.FsA1st).Sections[0].Bytes.Span];
        DebugInfo debug = new();
        MsxSdkModules.AddDos2(debug, Inputs, rom);
        MsxSdkModules.AddDiskRom(debug, Inputs, MsxModel.FsA1st, rom);
        debug.Modules.Should().HaveCount(4);

        for (int bank = 0; bank < 4; bank++)
        {
            DebugTestMemory memory = new();
            memory.Set(0x4000, rom[(bank * BankSize)..((bank + 1) * BankSize)]);
            string[] expected = ["", "", "", ""];
            expected[bank] = bank == 3 ? MsxSdkModules.DiskSource : "BankTail.asm";
            debug.Modules.Select(module => File(module, memory, 0x7FD0)).Should().Equal(expected);
        }

        DebugTestMemory kernel = new();
        kernel.Set(0, rom[((2 * BankSize) + 0x100)..(3 * BankSize)]);
        debug.Modules.Select(module => File(module, kernel, 0x026D)).Should().Equal("", "", "Functions.asm", "");

        // The names are the bank's own, and the banks can have one name for different routines.
        debug.Modules[0].TryResolve("HandleStatement", out long statement).Should().BeTrue();
        statement.Should().Be(rom[4] | (rom[5] << 8));
        debug.Modules[2].TryResolve("HandleStatement", out _).Should().BeFalse();
        debug.Modules[2].TryResolve("CallFunction", out long function).Should().BeTrue();
        function.Should().Be(0x026D);
        debug.Modules[0].TryResolve("CallFunction", out _).Should().BeFalse();
        debug.Modules[0].TryResolve("FindMappers", out long call).Should().BeTrue();
        debug.Modules[1].TryResolve("FindMappers", out long routine).Should().BeTrue();
        routine.Should().NotBe(call);
        debug.Modules[1].Documentation.Find("FindMappers")?.Value.Should().Be(routine);

        rom[0x100] ^= 0xFF;
        DebugInfo other = new();
        MsxSdkModules.AddDos2(other, Inputs, rom);
        other.Modules.Should().BeEmpty("the source is not that ROM's");

        static string File(IDebugModule module, IDebugMemory memory, uint address) =>
            Path.GetFileName(module.Position(memory, address)?.Chain[0].Path) ?? "";
    }
}
