// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's OS7 source assembles to the NTSC OS7 ROM, the ColecoVision's and the Adam's, and with PAL set the PAL
///  one, its EOS source to the first half of the Adam's EOS chip, its SmartWriter source to SmartWriter's three ROMs
///  and the second half of EOS's chip, its SmartBASIC source to the program SmartBASIC's Data Pack loads, its keyboard
///  firmware source to the keyboard 6801's ROM, and the debugger shows the Z80's sources where the machine runs those
///  ROMs.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_COLECO_ROMS</c> (MAME's sets unzipped by set); the tests that need it are
///   inconclusive without it. The SmartBASIC Data Pack comparison needs <c>RETROCORE_COLECO_MEDIA</c> (MAME's
///   software lists unzipped by list) instead.
///  </para>
/// </remarks>
[TestClass]
public sealed class ColecoRomSourceTests
{
    private const string Os7Hash = "990BF1956F10207D8781B619EB74F89B00D921C8D45C95C334C16C8CCECA09AD";

    private const string PalOs7Hash = "FB4A898EB93B19B36773D87A6C70EB28F981B2686BEBDD2D431B05DCDF9CFFD4";

    private const string EosHash = "CD012DB8816FCEBF0790FBC30F16D003ECD9CCFEA844451C04B4A78C631CCED3";

    private const string SmartWriterHash = "4474B3BE5E759E926BDCD54148134559AF214C8DC267632710E0F96276A1F9E3";

    private const string SmartBasicHash = "0BD8401E379D3085A050CFE36FF11795EAA2402361D0091FABAAA1F3A9F020DC";

    private const string MasterHash = "79BC2380E05AFBFF9BB777E104BBABC6CAD5C24C0805CBE8E34394E6D5FC1FAD";

    private const string KeyboardHash = "679F1700D086ECD27C084B7615AEF4C7D7B7062FF23CC0C2F9C4709F421732BE";

    private const string PrinterHash = "D0A34BBF31A7C1C2E38CC94AACCEE9B4AFD703845A68A0C216C37943F40CCA5A";

    private const string DataPackHash = "EBE5543871078B8ABFFC8DB93E139744648EABCAAEC93E17B04F2DBAA9764DE4";

    private const string DiskHash = "1DA7DA84FF6FF8F147E847A351DEA0E47B93487618690415967C8EFF94918111";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco");

    /// <summary>
    ///  OS7's source assembles to the NTSC ROM's 8K.
    /// </summary>
    [TestMethod]
    public void Os7SourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source));
        result.Sections[0].Bytes.Length.Should().Be(ColecoRoms.Os7Size);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(Os7Hash);
    }

    /// <summary>
    ///  With PAL set to 1, OS7's source assembles to the PAL ROM's 8K.
    /// </summary>
    [TestMethod]
    public void PalOs7SourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source), pal: true);
        result.Sections[0].Bytes.Length.Should().Be(ColecoRoms.Os7Size);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(PalOs7Hash);
    }

    /// <summary>
    ///  EOS's source assembles to 8K at $E000, where SmartWriter copies it.
    /// </summary>
    [TestMethod]
    public void EosSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleEos(Path.Join(Inputs, ColecoSdkModules.EosSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.EosOrigin);
        result.Sections[0].Bytes.Length.Should().Be(ColecoSdkModules.EosSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(EosHash);
    }

    /// <summary>
    ///  SmartWriter's source assembles to 32K at $0000, the lower half of memory at power-on.
    /// </summary>
    [TestMethod]
    public void SmartWriterSourceMatchesTheRom()
    {
        string source = Path.Join(Inputs, ColecoSdkModules.SmartWriterSource);
        AssemblyResult result = ColecoSdkModules.AssembleSmartWriter(source);
        result.Sections[0].Origin.Should().Be(0);
        result.Sections[0].Bytes.Length.Should().Be(ColecoSdkModules.SmartWriterImageSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(SmartWriterHash);
    }

    /// <summary>
    ///  With the dumps present, SmartWriter's source is byte for byte its three ROMs, then the second half of EOS's chip.
    /// </summary>
    [TestMethod]
    public void SmartWriterSourceMatchesTheDumps()
    {
        string[] dumps =
        [
            Path.Join("adam", "alf @1 rev 57 e3d5.u8"),
            Path.Join("adam", "alf @2 rev 57 ae6a.u20"),
            Path.Join("adam", "alf @3 rev 57 8534.u21"),
            Path.Join("adam", "eos 6 rev 57 08dd.u22")
        ];

        List<byte> chips = [];
        foreach (string dump in dumps)
        {
            string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
            if (path is null || !File.Exists(path))
            {
                Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
            }

            byte[] chip = File.ReadAllBytes(path);
            chips.AddRange(dump == dumps[^1] ? chip.AsSpan(ColecoSdkModules.EosSize) : chip);
        }

        string source = Path.Join(Inputs, ColecoSdkModules.SmartWriterSource);
        ReadOnlySpan<byte> built = ColecoSdkModules.AssembleSmartWriter(source).Sections[0].Bytes.Span;
        built.CommonPrefixLength(chips.ToArray()).Should().Be(chips.Count, "the source should assemble to SmartWriter");
        built.Length.Should().Be(chips.Count);
    }

    /// <summary>
    ///  SmartBASIC's source assembles to 28K at $0100, where its Data Pack's boot block loads it.
    /// </summary>
    [TestMethod]
    public void SmartBasicSourceMatchesTheProgram()
    {
        AssemblyResult result = ColecoSdkModules.AssembleSmartBasic(Path.Join(Inputs, ColecoSdkModules.SmartBasicSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.SmartBasicOrigin);
        result.Sections[0].Bytes.Length.Should().Be(ColecoSdkModules.SmartBasicSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(SmartBasicHash);
    }

    /// <summary>
    ///  With MAME's Data Pack images present, SmartBASIC's source is byte for byte the file BASICPGM on its tape: the
    ///  28 blocks from block 2, which the image holds in order, 1K each.
    /// </summary>
    [TestMethod]
    public void SmartBasicSourceMatchesTheDataPack()
    {
        string image = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        try
        {
            ReadOnlySpan<byte> program = File.ReadAllBytes(image).AsSpan(2 * 1024, ColecoSdkModules.SmartBasicSize);
            string source = Path.Join(Inputs, ColecoSdkModules.SmartBasicSource);
            ReadOnlySpan<byte> built = ColecoSdkModules.AssembleSmartBasic(source).Sections[0].Bytes.Span;
            built.CommonPrefixLength(program).Should().Be(program.Length, "the source should assemble to BASICPGM");
            built.Length.Should().Be(program.Length);
        }
        finally
        {
            File.Delete(image);
        }
    }

    private static void FirmwareMatchesTheDump(AssemblyResult result, string dump)
    {
        string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
        }

        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        ReadOnlySpan<byte> chip = File.ReadAllBytes(path);
        built.CommonPrefixLength(chip).Should().Be(chip.Length, $"the source should assemble to {dump}");
        built.Length.Should().Be(chip.Length);
    }

    /// <summary>
    ///  With the dump present, EOS's source is byte for byte the first half of its chip.
    /// </summary>
    [TestMethod]
    public void EosSourceMatchesTheDump()
    {
        string dump = Path.Join("adam", "eos 6 rev 57 08dd.u22");
        string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
        }

        AssemblyResult result = ColecoSdkModules.AssembleEos(Path.Join(Inputs, ColecoSdkModules.EosSource));
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        ReadOnlySpan<byte> chip = File.ReadAllBytes(path).AsSpan(0, ColecoSdkModules.EosSize);
        built.CommonPrefixLength(chip).Should().Be(chip.Length, "the source should assemble to EOS's first half");
        built.Length.Should().Be(chip.Length);
    }

    /// <summary>
    ///  The ADAMnet master firmware's source assembles to 2K at $F800, the top of the 6801's memory.
    /// </summary>
    [TestMethod]
    public void MasterSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleMaster(Path.Join(Inputs, ColecoSdkModules.MasterSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.FirmwareOrigin);
        result.Sections[0].Bytes.Length.Should().Be(AdamRoms.MicrocontrollerSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(MasterHash);
    }

    /// <summary>
    ///  With the dump present, the ADAMnet master firmware's source is byte for byte the master's ROM.
    /// </summary>
    [TestMethod]
    public void MasterSourceMatchesTheDump() =>
        FirmwareMatchesTheDump(
            ColecoSdkModules.AssembleMaster(Path.Join(Inputs, ColecoSdkModules.MasterSource)),
            Path.Join("adam", "master rev a 174b.u6"));

    /// <summary>
    ///  The keyboard firmware's source assembles to 2K at $F800, the top of the 6801's memory.
    /// </summary>
    [TestMethod]
    public void KeyboardSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleKeyboard(Path.Join(Inputs, ColecoSdkModules.KeyboardSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.FirmwareOrigin);
        result.Sections[0].Bytes.Length.Should().Be(AdamRoms.MicrocontrollerSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(KeyboardHash);
    }

    /// <summary>
    ///  With the dump present, the keyboard firmware's source is byte for byte the keyboard's ROM.
    /// </summary>
    [TestMethod]
    public void KeyboardSourceMatchesTheDump() =>
        FirmwareMatchesTheDump(
            ColecoSdkModules.AssembleKeyboard(Path.Join(Inputs, ColecoSdkModules.KeyboardSource)),
            Path.Join("adam_kb", "keyboard.u2"));

    /// <summary>
    ///  The printer firmware's source assembles to 2K at $F800, the top of the 6801's memory.
    /// </summary>
    [TestMethod]
    public void PrinterSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssemblePrinter(Path.Join(Inputs, ColecoSdkModules.PrinterSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.FirmwareOrigin);
        result.Sections[0].Bytes.Length.Should().Be(AdamRoms.MicrocontrollerSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(PrinterHash);
    }

    /// <summary>
    ///  With the dump present, the printer firmware's source is byte for byte the printer's ROM.
    /// </summary>
    [TestMethod]
    public void PrinterSourceMatchesTheDump() =>
        FirmwareMatchesTheDump(
            ColecoSdkModules.AssemblePrinter(Path.Join(Inputs, ColecoSdkModules.PrinterSource)),
            Path.Join("adam_prn", "printer.u2"));

    /// <summary>
    ///  The Digital Data Pack firmware's source assembles to 2K at $F800, the top of the 6801's memory.
    /// </summary>
    [TestMethod]
    public void DataPackSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleDataPack(Path.Join(Inputs, ColecoSdkModules.DataPackSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.FirmwareOrigin);
        result.Sections[0].Bytes.Length.Should().Be(AdamRoms.MicrocontrollerSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(DataPackHash);
    }

    /// <summary>
    ///  With the dump present, the Digital Data Pack firmware's source is byte for byte the data drives' ROM.
    /// </summary>
    [TestMethod]
    public void DataPackSourceMatchesTheDump() =>
        FirmwareMatchesTheDump(
            ColecoSdkModules.AssembleDataPack(Path.Join(Inputs, ColecoSdkModules.DataPackSource)),
            Path.Join("adam_ddp", "tape rev a 8865.u24"));

    /// <summary>
    ///  The disk drive firmware's source assembles to 4K at $F000, the top of the 6801's memory.
    /// </summary>
    [TestMethod]
    public void DiskSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleDisk(Path.Join(Inputs, ColecoSdkModules.DiskSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.DiskFirmwareOrigin);
        result.Sections[0].Bytes.Length.Should().Be(AdamRoms.DiskSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(DiskHash);
    }

    /// <summary>
    ///  With the dump present, the disk drive firmware's source is byte for byte the disk drive's ROM.
    /// </summary>
    [TestMethod]
    public void DiskSourceMatchesTheDump() =>
        FirmwareMatchesTheDump(
            ColecoSdkModules.AssembleDisk(Path.Join(Inputs, ColecoSdkModules.DiskSource)),
            Path.Join("adam_fdc", "adam disk u10 ad 31 rev a 09-27-84.u10"));

    /// <summary>
    ///  With <c>roms: sdk</c> the ColecoVision runs the SDK's build of OS7, says so, and the debugger shows its source.
    /// </summary>
    [TestMethod]
    public void SdkBuildRunsAndShowsItsSource()
    {
        using ColecoDebugTarget target = ColecoDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["controllers"] = false
        });

        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("OS7 (8K), from the SDK's source");
        target.Machine.Bus.Os7.ToArray().Should().Equal(
            ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source)).Sections[0].Bytes.ToArray());

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Count.Should().Be(1);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the chip, the ColecoVision's and the Adam's alike.
    /// </summary>
    [TestMethod]
    public void Os7SourceMatchesTheDumps()
    {
        ReadOnlySpan<byte> built = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source))
            .Sections[0].Bytes.Span;

        string[] dumps = [Path.Join("coleco", "313_10031-4005_73108a.u2"), Path.Join("adam", "os7.u2")];
        foreach (string dump in dumps)
        {
            string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
            if (path is null || !File.Exists(path))
            {
                Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
            }

            byte[] chip = File.ReadAllBytes(path);
            built.CommonPrefixLength(chip).Should().Be(chip.Length, $"the source should assemble to {dump}");
            built.Length.Should().Be(chip.Length);
        }
    }

    /// <summary>
    ///  With MAME's sets present, the Adam's whole set built from the sources is byte for byte the dumps: OS7,
    ///  SmartWriter's three ROMs, the EOS chip (EOS and SmartWriter's last 8K) and the five 6801 ROMs.
    /// </summary>
    [TestMethod]
    public void AdamSetMatchesTheDumps()
    {
        AdamRoms dumps = AdamMameTraces.LoadAdamRomsOrSkip(dataPack: true, disk: true, printer: true);
        AdamRoms built = ColecoSdkModules.BuildAdamRoms(Inputs);
        built.Os7.ToArray().Should().Equal(dumps.Os7.ToArray());
        built.SmartWriter.ToArray().Should().Equal(dumps.SmartWriter.ToArray());
        built.Eos.ToArray().Should().Equal(dumps.Eos.ToArray());
        built.Master.ToArray().Should().Equal(dumps.Master.ToArray());
        built.Keyboard.ToArray().Should().Equal(dumps.Keyboard.ToArray());
        built.DataPack.ToArray().Should().Equal(dumps.DataPack.ToArray());
        built.Disk.ToArray().Should().Equal(dumps.Disk.ToArray());
        built.Printer.ToArray().Should().Equal(dumps.Printer.ToArray());
    }

    /// <summary>
    ///  With the dump present, the PAL build is byte for byte <c>colecop</c>'s chip.
    /// </summary>
    [TestMethod]
    public void PalOs7SourceMatchesTheDump()
    {
        string dump = Path.Join("colecop", "r72114a_8317.u2");
        string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
        }

        byte[] chip = File.ReadAllBytes(path);
        ReadOnlySpan<byte> built = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source), pal: true)
            .Sections[0].Bytes.Span;

        built.CommonPrefixLength(chip).Should().Be(chip.Length, $"the source should assemble to {dump}");
        built.Length.Should().Be(chip.Length);
    }

    /// <summary>
    ///  The debugger adds OS7's source for the ROM it assembles to, on both machines, and not for another; on the Adam
    ///  EOS's and SmartWriter's sources too.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheSources()
    {
        string directory = ColecoMameTraces.Directory ?? "";
        if (!File.Exists(Path.Join(directory, "coleco", "313_10031-4005_73108a.u2"))
            || !File.Exists(Path.Join(directory, "adam", "os7.u2"))
            || !File.Exists(Path.Join(directory, "adam_kb", "keyboard.u2")))
        {
            Assert.Inconclusive(
                "Set RETROCORE_COLECO_ROMS to a folder with MAME's coleco, adam and adam_kb sets unzipped.");
        }

        using (ColecoDebugTarget coleco = ColecoDebugTarget.Launch(Args(directory)))
        {
            Modules(coleco).Should().Be(1);
        }

        using (AdamDebugTarget adam = AdamDebugTarget.Launch(Args(directory)))
        {
            Modules(adam).Should().Be(10, "OS 7, EOS, SmartWriter, SmartBASIC and the six MC6801s' firmware");

            // EOS's source applies where SmartWriter has copied EOS to RAM, at EOS_START ($F832).
            DebugInfo debug = new();
            adam.AddSdkModules(debug, Inputs);
            debug.Modules[1].Position(adam, 0xF832).Should().BeNull("EOS isn't in RAM yet");
            adam.Machine.Run(ColecoTiming.ClockHertz / 10);
            debug.Modules[1].Position(adam, 0xF832).Should().NotBeNull("SmartWriter has copied EOS to RAM");

            // SmartWriter's source applies in its ROMs, at WP_START ($0100), and where it copies its paging code to
            // RAM, at BLOCK_TO_BUFFER ($A7C3), once it has started.
            debug.Modules[2].Position(adam, 0x0100).Should().NotBeNull("SmartWriter's ROMs are the lower half");
            debug.Modules[3].Position(adam, 0x0100).Should().BeNull("SmartBASIC's source applies only once loaded");
            debug.Modules[2].Position(adam, 0xA7C3).Should().BeNull("SmartWriter hasn't copied its paging code yet");
            adam.Machine.Run(ColecoTiming.ClockHertz * 3);
            debug.Modules[2].Position(adam, 0xA7C3).Should().NotBeNull("SmartWriter has copied its paging code");
        }

        string folder = Directory.CreateTempSubdirectory("retrocore-os7").FullName;
        try
        {
            byte[] changed = File.ReadAllBytes(Path.Join(directory, "coleco", "313_10031-4005_73108a.u2"));
            changed[^1] ^= 0xFF;
            File.WriteAllBytes(Path.Join(folder, "313_10031-4005_73108a.u2"), changed);
            using ColecoDebugTarget other = ColecoDebugTarget.Launch(Args(folder));
            Modules(other).Should().Be(0, "the source is not that ROM's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonObject Args(string folder) => new()
        {
            ["romDirectory"] = folder,
            ["controllers"] = false
        };

        static int Modules(IDebugTarget target)
        {
            DebugInfo debug = new();
            target.Program.AddSdkModules(debug, Inputs);
            return debug.Modules.Count;
        }
    }
}
