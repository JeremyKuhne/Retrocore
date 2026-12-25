// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Trs80;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the Color Computer's Color BASIC, versions 1.0 to 1.3, Extended Color
///  BASIC, versions 1.0 and 1.1, Disk Extended Color BASIC, versions 1.0 and 1.1, the CoCo 3's ROM, and the Deluxe
///  RS-232 Program Pak's terminal ROM.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With the dumps in <c>RETROCORE_COCO_ROMS</c> or
///   <c>%USERPROFILE%\Retrocore\coco-roms\extract</c>, each also compares byte for byte, which names the first
///   difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class CocoRomSourceTests
{
    /// <summary>
    ///  Color BASIC builds byte-identically for each version.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="expectedHash">The SHA-256 of that version's 8K ROM.</param>
    [TestMethod]
    [DataRow(10, "384183ABB962AA298C38A4DE7F86B6712FEDDF6BA4C85B49E05E3C76318335DC")]
    [DataRow(11, "F772EE5EC3CE3BFC455098C0C9ACA2B5C42B6AA1F998BB5113CA2250BFBF2C27")]
    [DataRow(12, "40413D0F8BC1BB345FFE49404B3BF645A5417B02F32266536F6566DBF9CA70FB")]
    [DataRow(13, "5375B1CAEF9DF815B781D9CD6DF81ECDADDD2642B06A01ADAC521E40F1329751")]
    public void ColorBasicMatchesTheVersion(int version, string expectedHash)
    {
        AssemblyResult result = CocoSdkModules.AssembleColorBasic(Source("ColorBasic.asm"), version);
        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
        CocoSdkModules.VersionOf(result.Sections[0].Bytes.Span).Should().Be(version);
    }

    /// <summary>
    ///  With the dumps, each version compares byte for byte.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="dump">The dump, under MAME's name.</param>
    [TestMethod]
    [DataRow(10, "coco/bas10.rom")]
    [DataRow(11, "coco/bas11.rom")]
    [DataRow(12, "coco/bas12.rom")]
    [DataRow(13, "coco2b/bas13.rom")]
    public void ColorBasicMatchesTheDump(int version, string dump)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
            ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

        string path = Path.Join(directory, dump);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"The Color BASIC dump ({path}) is missing.");
        }

        byte[] expected = File.ReadAllBytes(path);
        ReadOnlySpan<byte> actual = CocoSdkModules.AssembleColorBasic(Source("ColorBasic.asm"), version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${CocoSdkModules.ColorBasicOrigin + first:X4}");
    }

    /// <summary>
    ///  Extended Color BASIC builds byte-identically for each version.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="expectedHash">The SHA-256 of that version's 8K ROM.</param>
    [TestMethod]
    [DataRow(10, "36CE538D261FA727152C41F66FE6B310268EFE19F3EF7365E0BBC6D84A5A957E")]
    [DataRow(11, "A18F270D3495D82B9F515DE049F46253A623A2D9B1BB226C9AD338508344C5EE")]
    public void ExtendedBasicMatchesTheVersion(int version, string expectedHash)
    {
        AssemblyResult result = CocoSdkModules.AssembleExtendedBasic(Source("ExtendedBasic.asm"), version);
        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
        CocoSdkModules.ExtendedVersionOf(result.Sections[0].Bytes.Span).Should().Be(version);
    }

    /// <summary>
    ///  With the dumps, each Extended BASIC version compares byte for byte.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="dump">The dump, under MAME's name.</param>
    [TestMethod]
    [DataRow(10, "coco/extbas10.rom")]
    [DataRow(11, "coco/extbas11.rom")]
    public void ExtendedBasicMatchesTheDump(int version, string dump)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
            ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

        string path = Path.Join(directory, dump);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"The Extended BASIC dump ({path}) is missing.");
        }

        byte[] expected = File.ReadAllBytes(path);
        ReadOnlySpan<byte> actual = CocoSdkModules.AssembleExtendedBasic(Source("ExtendedBasic.asm"), version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${CocoSdkModules.ExtendedBasicOrigin + first:X4}");
    }

    /// <summary>
    ///  A Color Computer runs on Color BASIC built from the source alone, with no dumps: it signs on and runs a line.
    /// </summary>
    [TestMethod]
    public void ColorBasicBootsFromTheSource()
    {
        AssemblyResult result = CocoSdkModules.AssembleColorBasic(Source("ColorBasic.asm"), 12);
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco2, RamKilobytes = 16 },
            CocoRoms.ForCoco12(result.Sections[0].Bytes.Span, []));

        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("COLOR BASIC 1.2").And.Contain("OK");
        CocoMachineTests.Type(machine, "PRINT 6*7\r");
        CocoMachineTests.Screen(machine).Should().Contain(" 42 ");
    }

    /// <summary>
    ///  A Color Computer runs on Color BASIC and Extended Color BASIC built from the sources, with no dumps, for the
    ///  pairings they shipped in: Extended BASIC signs on, and its functions, PRINT USING and graphics work.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Color BASIC 1.0 predates 64K boards: it never drives PIA 0's columns, so it reads a 64K board's RAM size
    ///   jumper as 4K chips, and the SAM then repeats RAM every 4K. It runs with 16K.
    ///  </para>
    /// </remarks>
    /// <param name="color">Color BASIC's version.</param>
    /// <param name="extended">Extended BASIC's version.</param>
    /// <param name="ramKilobytes">The RAM fitted.</param>
    [TestMethod]
    [DataRow(10, 10, 16)]
    [DataRow(11, 10, 64)]
    [DataRow(12, 11, 64)]
    [DataRow(13, 11, 64)]
    public void ExtendedBasicBootsFromTheSource(int color, int extended, int ramKilobytes)
    {
        AssemblyResult colorBasic = CocoSdkModules.AssembleColorBasic(Source("ColorBasic.asm"), color);
        AssemblyResult extendedBasic = CocoSdkModules.AssembleExtendedBasic(Source("ExtendedBasic.asm"), extended);
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco2, RamKilobytes = ramKilobytes },
            CocoRoms.ForCoco12(colorBasic.Sections[0].Bytes.Span, extendedBasic.Sections[0].Bytes.Span));

        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain($"EXTENDED COLOR BASIC 1.{extended - 10}").And.Contain("OK");
        CocoMachineTests.Type(machine, "PRINT HEX$(&HBEEF);SQR(16);INSTR(\"ABCD\",\"C\")\r");
        CocoMachineTests.Screen(machine).Should().Contain("BEEF 4  3 ");
        CocoMachineTests.Type(machine, "PRINT USING \"##.##\";3.14159\r");
        CocoMachineTests.Screen(machine).Should().Contain(" 3.14");
        CocoMachineTests.Type(machine, "PMODE 4,1:PCLS:LINE(0,0)-(10,0),PSET:PRINT PPOINT(5,0);PPOINT(5,1)\r");
        CocoMachineTests.Screen(machine).Should().Contain(" 1  0 ");
    }

    /// <summary>
    ///  Disk Extended Color BASIC builds byte-identically for each version.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="expectedHash">The SHA-256 of that version's 8K ROM.</param>
    [TestMethod]
    [DataRow(10, "8C86C83720043525029797DD3DEFD0FD285651549A373117304CC470E8E61F91")]
    [DataRow(11, "1C40C5A74E72EDAEECC2511FEE1AAB347EAE2C3D5FC6778CB622E3DF14D63157")]
    public void DiskBasicMatchesTheVersion(int version, string expectedHash)
    {
        AssemblyResult result = CocoSdkModules.AssembleDiskBasic(Source("DiskBasic.asm"), version);
        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
        CocoSdkModules.DiskVersionOf(result.Sections[0].Bytes.Span).Should().Be(version);
    }

    /// <summary>
    ///  With the dumps, each Disk BASIC version compares byte for byte.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="dump">The dump, under MAME's name.</param>
    [TestMethod]
    [DataRow(10, "coco_fdc/disk10.rom")]
    [DataRow(11, "coco_fdc/disk11.rom")]
    public void DiskBasicMatchesTheDump(int version, string dump)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
            ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

        string path = Path.Join(directory, dump);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"The Disk BASIC dump ({path}) is missing.");
        }

        byte[] expected = File.ReadAllBytes(path);
        ReadOnlySpan<byte> actual = CocoSdkModules.AssembleDiskBasic(Source("DiskBasic.asm"), version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${CocoSdkModules.DiskBasicOrigin + first:X4}");
    }

    /// <summary>
    ///  A Color Computer with the disk controller runs on all three BASICs built from the sources, with no dumps:
    ///  Disk BASIC signs on, and saves, lists, loads and runs a program on a formatted disk.
    /// </summary>
    /// <param name="color">Color BASIC's version.</param>
    /// <param name="extended">Extended BASIC's version.</param>
    /// <param name="disk">Disk BASIC's version.</param>
    [TestMethod]
    [DataRow(11, 10, 10)]
    [DataRow(12, 11, 11)]
    public void DiskBasicBootsFromTheSource(int color, int extended, int disk)
    {
        AssemblyResult colorBasic = CocoSdkModules.AssembleColorBasic(Source("ColorBasic.asm"), color);
        AssemblyResult extendedBasic = CocoSdkModules.AssembleExtendedBasic(Source("ExtendedBasic.asm"), extended);
        AssemblyResult diskBasic = CocoSdkModules.AssembleDiskBasic(Source("DiskBasic.asm"), disk);
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco2, RamKilobytes = 64 },
            CocoRoms.ForCoco12(colorBasic.Sections[0].Bytes.Span, extendedBasic.Sections[0].Bytes.Span),
            new CocoDiskController(diskBasic.Sections[0].Bytes.Span));

        machine.Bus.DiskController?.Drives[0].Insert(JvcFormat.Formatted(), "formatted", "dsk");
        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain($"DISK EXTENDED COLOR BASIC 1.{disk - 10}");

        CocoMachineTests.Type(machine, "10 print \"saved\";6*7\rsave \"hello\"\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "new\rdir\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("HELLO").And.Contain("BAS");
        CocoMachineTests.Type(machine, "load \"hello\"\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("SAVED 42");
        CocoMachineTests.Type(machine, "print free(0)\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain(" 67 ");
    }

    /// <summary>
    ///  The CoCo 3's 32 KB ROM builds byte-identically from Extended and Color BASIC with <c>COCO3</c> set and
    ///  <c>Coco3.asm</c>.
    /// </summary>
    [TestMethod]
    public void Coco3MatchesTheRom()
    {
        Coco3Assembly rom = CocoSdkModules.AssembleCoco3(Path.Join(AppContext.BaseDirectory, "Inputs", "Coco"));
        rom.ExtendedBasic.Diagnostics.Should().BeEmpty();
        rom.ColorBasic.Diagnostics.Should().BeEmpty();
        rom.Coco3.Diagnostics.Should().BeEmpty();
        rom.Image.Should().HaveCount(CocoRoms.Coco3Size);
        string hash = Convert.ToHexString(SHA256.HashData(rom.Image));
        hash.Should().Be("AD358430568250EB8330A37F85361D9CE67E5AE6D5A28C17B31802CD3953A5D2");
        CocoSdkModules.IsCoco3Rom(rom.Image).Should().BeTrue();
    }

    /// <summary>
    ///  With the dump, the CoCo 3's ROM compares byte for byte.
    /// </summary>
    [TestMethod]
    public void Coco3MatchesTheDump()
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
            ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

        string path = Path.Join(directory, "coco3", "coco3.rom");
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"The CoCo 3 dump ({path}) is missing.");
        }

        byte[] expected = File.ReadAllBytes(path);
        byte[] actual = CocoSdkModules.AssembleCoco3(Path.Join(AppContext.BaseDirectory, "Inputs", "Coco")).Image;
        int first = actual.AsSpan().CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${CocoSdkModules.ExtendedBasicOrigin + first:X4}");
    }

    /// <summary>
    ///  A CoCo 3 runs on its ROM built from the sources, with no dumps: it signs on as Extended Color BASIC 2.0, and
    ///  Super Extended BASIC's text and graphics commands work.
    /// </summary>
    [TestMethod]
    public void Coco3BootsFromTheSource()
    {
        Coco3Assembly rom = CocoSdkModules.AssembleCoco3(Path.Join(AppContext.BaseDirectory, "Inputs", "Coco"));
        CocoMachine machine = new(new() { Model = CocoModel.Coco3, RamKilobytes = 128 }, CocoRoms.ForCoco3(rom.Image));

        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("EXTENDED COLOR BASIC 2.0").And.Contain("OK");
        CocoMachineTests.Type(machine, "HSCREEN 2:HSET(10,10,3):A=HPOINT(10,10):HSCREEN 0:PRINT A;LPEEK(&H7A000)\r");
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain(" 3 ");
        CocoMachineTests.Type(machine, "WIDTH 40\rPRINT 6*7\r");
        machine.Bus.Gime?.CompatibleVideo.Should().BeFalse();
        CocoMachineTests.Screen(machine).Should().Contain("42");
    }

    /// <summary>
    ///  Each clone's Color and Extended BASIC and the Micro-SEP 1600's Spanish BASIC, or the Micro-SEP Model 3's one
    ///  ROM, build byte-identically, and with the dumps compare byte for byte.
    /// </summary>
    /// <param name="model">The clone.</param>
    /// <param name="colorHash">The SHA-256 of its Color BASIC, or of the Model 3's ROM.</param>
    /// <param name="extendedHash">The SHA-256 of its Extended BASIC, or null for the Model 3.</param>
    /// <param name="spanishHash">The SHA-256 of the Micro-SEP 1600's Spanish BASIC, else null.</param>
    [TestMethod]
    [DataRow(
        CocoModel.Cp400,
        "8FD3FC95F4A495D508147C15A527314EC2379965FFC569F23A790169268649A4",
        "C086F74E0E4388B3D8BB3DC3BAB0C8EA1497DCD37B0ECD6AD9FA778BAFE78A53")]
    [DataRow(
        CocoModel.Mx1600,
        "05720AA2694B61E9F254F441A487D0B64667D75BB9BF4D6FA2AC8EB3355D3D46",
        "E9314D9B2F0F39DEEB8EA274FCA84D97DE12D15371BFB40E3A72A6C430BFAB4F")]
    [DataRow(
        CocoModel.Color64,
        "BF62534364E80E93B373E48AE6500F812A00CC16CA2719770F49C1E5959CE4D0",
        "FCA2EA6B4E0169B236C28DB663FCB01D6BDB0C67801A8D7633BAF5D6319E44C3")]
    [DataRow(
        CocoModel.Cd6809,
        "89CEE7FA68DC5185FDC6239865846F61D5275030B1F0FA66A13F9A4F2766BB21",
        "48DFA19ACAB2CEA09C36BC141C46AC6ACDE0D704D08FC621DA8348C16C585F7F")]
    [DataRow(CocoModel.Microsep3, "F36F49742A1CB2C342A789B360FBFB47A5D451A1CB84E7A5C7C1A78BE6E6941D", null)]
    [DataRow(
        CocoModel.Microsep1600,
        "D926E697536AC218722D12B43686437A5F3C44ED3E9D7F075DFB36103001AD10",
        "D5FE64BCED404F941A8A8C209101CA506E05E1A7B4DE3D80A47A735EBA292660",
        "4583E45CF774C45F5152489CD03121143B9AAB3468EC422DA63108551D56A71A")]
    public void ClonesMatchTheirRoms(CocoModel model, string colorHash, string? extendedHash, string? spanishHash = null)
    {
        CocoRoms built = CocoSdkModules.BuildClone(Path.Join(AppContext.BaseDirectory, "Inputs", "Coco"), model);
        ReadOnlyMemory<byte>[] roms = Roms(built);
        if (CocoTestRoms.CloneDirectory(model) is { } directory)
        {
            ReadOnlyMemory<byte>[] dumps = Roms(CocoRoms.Load(model, directory));
            for (int index = 0; index < roms.Length; index++)
            {
                roms[index].Span.CommonPrefixLength(dumps[index].Span).Should().Be(dumps[index].Length, $"ROM {index} differs there");
            }
        }

        IEnumerable<string?> expected = ((string?[])[colorHash, extendedHash, spanishHash]).Where(hash => hash is not null);
        roms.Select(rom => Convert.ToHexString(SHA256.HashData(rom.Span))).Should().Equal(expected);

        static ReadOnlyMemory<byte>[] Roms(CocoRoms roms) =>
            [.. ((ReadOnlyMemory<byte>[])[roms.ColorBasic, roms.ExtendedBasic, roms.Coco3, roms.HighRom]).Where(rom => !rom.IsEmpty)];
    }

    /// <summary>
    ///  A clone maker's own Disk BASIC builds byte-identically from <c>DiskBasic.asm</c>, the CP 450's with
    ///  <c>Cp450.asm</c> and the CD-6809's with <c>Ados.asm</c>, and with its dump compares byte for byte.
    /// </summary>
    /// <param name="model">The clone.</param>
    /// <param name="version">The version of Tandy's that it was made from.</param>
    /// <param name="expectedHash">The SHA-256 of the 8K ROM.</param>
    [TestMethod]
    [DataRow(CocoModel.Cp400, 11, "B4D7F1E07AF8D348BACAB4F9744CC62106517273F390A11935FC9C992A924C9D")]
    [DataRow(CocoModel.Cd6809, 10, "E4DB2B2DCE7E1B7B002EA12A6AA328563DE2FBC9DC887989A97A7FE58543F8ED")]
    public void CloneDiskBasicMatchesTheRom(CocoModel model, int version, string expectedHash)
    {
        AssemblyResult result = CocoSdkModules.AssembleDiskBasic(Source("DiskBasic.asm"), version, model);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> rom = result.Sections[0].Bytes.Span;
        int first = rom.CommonPrefixLength(CocoTestRoms.CloneDiskBasic(model));
        first.Should().Be(rom.Length, $"the first difference is at ${CocoSdkModules.DiskBasicOrigin + first:X4}");
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  The Deluxe RS-232 Program Pak's 4 KB terminal ROM builds byte-identically from <c>Rs232Pak.asm</c>.
    /// </summary>
    [TestMethod]
    public void Rs232PakMatchesTheRom()
    {
        AssemblyResult result = CocoSdkModules.AssembleRs232Pak(Source("Rs232Pak.asm"));
        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.Length.Should().Be(CocoRs232Pak.RomSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span))
            .Should().Be("25F3B915E0CF0B08FB30BC9F2D0CFB8A628CD70C5456A9EB2E65579DCFD4262F");
    }

    /// <summary>
    ///  With the dump, the RS-232 Pak's ROM compares byte for byte.
    /// </summary>
    [TestMethod]
    public void Rs232PakMatchesTheDump()
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
            ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

        if (!Directory.Exists(directory) || CocoRoms.LoadRs232Pak(directory) is not { } expected)
        {
            Assert.Inconclusive($"The RS-232 Pak's dump ({CocoRs232Pak.RomFileName}) is missing from '{directory}'.");
            return;
        }

        expected.Length.Should().Be(CocoRs232Pak.RomSize);
        ReadOnlySpan<byte> actual = CocoSdkModules.AssembleRs232Pak(Source("Rs232Pak.asm")).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${CocoSdkModules.Rs232PakOrigin + first:X4}");
    }

    private static string Source(string name) => Path.Join(AppContext.BaseDirectory, "Inputs", "Coco", name);
}
