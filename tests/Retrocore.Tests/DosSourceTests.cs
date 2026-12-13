// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's DOS 3.3 sources.
/// </summary>
[TestClass]
public sealed class DosSourceTests
{
    private const string Master1983 = "DOS 3.3 System Master - 680-0210-A (1982).dsk";
    private const string Master1980 = "DOS 3.3 System Master - 680-0051-01 (1980).dsk";
    private const int SectorSize = 256;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each build is pinned by digest, so no disk is needed: the System Master's image at $1B00, and DOS where it
    ///  runs at $9D00.
    /// </summary>
    /// <param name="master">Whether to build the master's image.</param>
    /// <param name="year">Which DOS 3.3: 1983 or 1980.</param>
    /// <param name="expectedHash">The SHA-256 of the build.</param>
    [TestMethod]
    [DataRow(true, 1983, "9D0B6F409670316185466A1BB134ADBBB45A8D7797DDE88606106044E9CC51EC")]
    [DataRow(false, 1983, "9C61CCD8982755420CA62DFCC2EFBD593404EF72A2C71F24FF5CE4B97B269E3D")]
    [DataRow(true, 1980, "BBE9AED7ABDC5F30F1BA133C6DD03BE7B10C17F9345A63C51F8DA5E5A6AD874F")]
    [DataRow(false, 1980, "58439F5BFE9F2916F5D76EB2B86031E3AF79F954A0B123A85585DCC23B0A8103")]
    public void BuildMatchesItsDigest(bool master, int year, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master, year);

        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.Length.Should().Be(master ? SdkModules.DosMasterSize : SdkModules.DosSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  DOS 3.2's builds are pinned by digest too: the System Master's image at $1B00, which is its tracks 0 to 2
    ///  as they load, and DOS where it runs at $9D00. DOS 3.2 reads no <c>YEAR</c>, so the year the host gives, which
    ///  the debugger can give as either, builds the same bytes.
    /// </summary>
    /// <param name="master">Whether to build the master's image.</param>
    /// <param name="year">The year the host gives, which DOS 3.2 ignores.</param>
    /// <param name="expectedHash">The SHA-256 of the build.</param>
    [TestMethod]
    [DataRow(true, 1983, "4FF1541783B21A69942C248EB9202B04CBD26BF8A81F51721F47A7C76AD40AFA")]
    [DataRow(false, 1983, "1C99E125C8A90ACA5EAD5DB0C733C1936E7102FC12D8FA179442D2CF792E07E2")]
    [DataRow(true, 1980, "4FF1541783B21A69942C248EB9202B04CBD26BF8A81F51721F47A7C76AD40AFA")]
    [DataRow(false, 1980, "1C99E125C8A90ACA5EAD5DB0C733C1936E7102FC12D8FA179442D2CF792E07E2")]
    public void Dos32BuildMatchesItsDigest(bool master, int year, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleDos(SdkModules.DosPath("Dos32.asm", s_inputs), master, year);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  Each root refuses a value the digests above don't check, with its own message, instead of building bytes
    ///  nothing checks: DOS 3.3 a <c>MASTER</c> other than 0 or 1 or a <c>YEAR</c> other than 1983 or 1980, and
    ///  DOS 3.2, which ignores <c>YEAR</c>, a <c>MASTER</c> other than 0 or 1. The options are built here, as
    ///  <see cref="SdkModules.AssembleDos"/> builds them, since it takes <c>MASTER</c> only as 0 or 1.
    /// </summary>
    /// <param name="root">The root's file, in the Dos folder.</param>
    /// <param name="master">The value given for <c>MASTER</c>.</param>
    /// <param name="year">The value given for <c>YEAR</c>.</param>
    /// <param name="message">Part of the message the root stops with.</param>
    [TestMethod]
    [DataRow("Dos33.asm", 2, 1983, "MASTER is 1")]
    [DataRow("Dos33.asm", 1, 1981, "YEAR is 1983 or 1980:")]
    [DataRow("Dos33.asm", 0, 1982, "YEAR is 1983 or 1980:")]
    [DataRow("Dos32.asm", 2, 1983, "MASTER is 1")]
    public void UncheckedBuildIsRefused(string root, int master, int year, string message)
    {
        string path = Path.GetFullPath(SdkModules.DosPath(root, s_inputs));
        AssemblyOptions options = new(
            ProcessorVariant.Mos6502,
            master != 0 ? SdkModules.DosMasterOrigin : SdkModules.DosOrigin,
            master != 0 ? SdkModules.DosMasterSize : SdkModules.DosSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["MASTER"] = master, ["YEAR"] = year }
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);

        result.Success.Should().BeFalse();
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    /// <summary>
    ///  With the System Masters in <c>%USERPROFILE%\Retrocore\iie-disks</c>, each year's master build compares
    ///  byte for byte with its master's tracks 0 to 2, which names the first difference.
    /// </summary>
    /// <param name="year">Which DOS 3.3: 1983 or 1980.</param>
    /// <param name="file">Its master's image.</param>
    [TestMethod]
    [DataRow(1983, Master1983)]
    [DataRow(1980, Master1980)]
    public void MasterBuildMatchesTheDisk(int year, string file)
    {
        byte[] disk = ReadMaster(file);
        ReadOnlySpan<byte> built = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master: true, year)
            .Sections[0]
            .Bytes
            .Span;

        byte[] expected = MasterImage(disk);
        int first = built.CommonPrefixLength(expected);
        first.Should().Be(expected.Length, $"the first difference is at ${SdkModules.DosMasterOrigin + first:X4}");
    }

    /// <summary>
    ///  DOS debugs at its own lines where it runs: the running build's bytes at $9D00 map RWTS's address-field
    ///  reader to its source.
    /// </summary>
    [TestMethod]
    public void RunningDosDebugsAtItsLines()
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        ReadOnlySpan<byte> dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master: false)
            .Sections[0]
            .Bytes
            .Span;

        for (int offset = 0; offset < dos.Length; offset++)
        {
            machine.Bus.Write((ushort)(SdkModules.DosOrigin + offset), dos[offset]);
        }

        AssertMapped(machine, "DiskII::ReadAddressField", "ReadAddress.asm", "RDADR16");
    }

    /// <summary>
    ///  With the System Masters, a IIe built from the SDK boots each to AppleSoft's prompt, and the DOS its
    ///  relocator moved to $9D00 debugs at the SDK's source lines.
    /// </summary>
    /// <param name="file">The master's image.</param>
    [TestMethod]
    [DataRow(Master1983)]
    [DataRow(Master1980)]
    public void BootedMasterDebugsAtItsLines(string file)
    {
        byte[] disk = ReadMaster(file);
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        machine.Bus.DiskII.SetFirmware(SdkModules.BuildDiskII(sectors: 16, s_inputs));
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk, proDosOrder: false), "DOS 3.3", "DSK");
        MediaRun.Until(
            new Apple2DebugTarget(machine, machine.Bus.Model),
            () => HasPrompt(machine),
            15UL * BasicMachines.IIeClock,
            "AppleSoft's prompt after DOS loads");

        AssertMapped(machine, "DiskII::ReadAddressField", "ReadAddress.asm", "RDADR16");
        AssertMapped(machine, "CallFileManager::ForDos", "FileManagerEntry.asm", "DOSENT");
    }

    // Asserts that a DOS label resolves where DOS runs, maps to its definition in the named source, and is reached by
    // Apple's name for it too.
    private static void AssertMapped(Apple2Machine machine, string label, string file, string appleName)
    {
        string name = label[(label.LastIndexOf(':') + 1)..];
        DebugInfo debug = new();
        SdkModules.AddTo(debug, Apple2Model.IIeEnhanced, s_inputs);
        long address = debug.Resolve(label);
        debug.Resolve(appleName).Should().Be(address, $"{appleName} is {label}'s historical name");
        address.Should().BeInRange(SdkModules.DosOrigin, SdkModules.DosOrigin + SdkModules.DosSize - 1);

        DebugPosition? position = debug.Position(new Apple2TestMemory(machine.Bus), (ushort)address);
        SourceLine line = position?.Chain[0] ?? throw new AssertFailedException($"No source for {label}.");
        line.Path.Should().Be(Path.GetFullPath(SdkModules.DosPath(file, s_inputs)));
        File.ReadAllLines(line.Path)
            .Take(line.Line)
            .Select(text => text.Trim())
            .Last(text => text.Length > 1 && (text[^1] == ':' && text[..^1].All(char.IsAsciiLetterOrDigit)
                || text.StartsWith(".proc ", StringComparison.Ordinal)))
            .Should()
            .BeOneOf($"{name}:", $".proc {name}");
    }

    // A System Master's image, or inconclusive.
    private static byte[] ReadMaster(string file)
    {
        string path = Path.Join(ExternalTestData.Root, "iie-disks", file);
        if (!File.Exists(path)) { Assert.Inconclusive($"The DOS 3.3 System Master ({path}) is missing."); }

        return File.ReadAllBytes(path);
    }

    // A master's DOS as BOOT 1 and BOOT 2 load it: track 0 sectors 0-9 at $3600-$3FFF, and the sectors after
    // them, through track 2 sector 4, at $1B00-$35FF. The image's sectors are in DOS order.
    private static byte[] MasterImage(byte[] disk)
    {
        byte[] image = new byte[SdkModules.DosMasterSize];
        for (int sector = 0; sector < 10; sector++)
        {
            disk.AsSpan(sector * SectorSize, SectorSize).CopyTo(image.AsSpan(0x1B00 + (sector * SectorSize)));
        }

        for (int page = 0; page < 0x1B; page++)
        {
            int sector = 10 + page;
            disk.AsSpan(sector * SectorSize, SectorSize).CopyTo(image.AsSpan(page * SectorSize));
        }

        return image;
    }

    // A line of the text screen starts with AppleSoft's ] prompt.
    private static bool HasPrompt(Apple2Machine machine) =>
        Enumerable.Range(0, 24).Any(row => machine.Bus.Peek((ushort)(0x0400 + (row % 8 * 128) + (row / 8 * 40))) == 0xDD);
}
