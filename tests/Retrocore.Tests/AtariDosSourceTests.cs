// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for Atari DOS 2.0S, <c>Dos2.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the build, so no disk is needed. With Atari's master disk
///   (<see cref="AtariDiskTests.MasterDisk"/>), the build also compares with the disk byte for byte, and the DOS it
///   boots debugs at the source's lines.
///  </para>
/// </remarks>
[TestClass]
public sealed class AtariDosSourceTests
{
    private const int SectorSize = 128;
    private const int BootSectors = 3;
    private const int HeaderSize = 16;

    // Where the boot sectors run on into DOS.SYS's own first bytes, which it loads over them.
    private const int DosFile = 0x07CB;

    /// <summary>
    ///  The source assembles without diagnostics to DOS as it is in memory, pinned by its SHA-256.
    /// </summary>
    [TestMethod]
    public void BuildMatchesItsDigest()
    {
        ReadOnlySpan<byte> bytes = Assemble();
        bytes.Length.Should().Be(AtariSdkModules.DosSize);
        Convert.ToHexString(SHA256.HashData(bytes))
            .Should().Be("41F292010E3BD6147F6C7E560FA5EFB76B1E4B7834C18DCD076AABED1088AD0E");
    }

    /// <summary>
    ///  The build is the master disk's: its boot sectors, and its DOS.SYS, followed through its sectors' links from the
    ///  one the boot record names.
    /// </summary>
    [TestMethod]
    public void BuildMatchesTheMasterDisk()
    {
        byte[] image = AtariDiskTests.MasterDisk();
        byte[] build = Assemble();
        image.AsSpan(HeaderSize, BootSectors * SectorSize).SequenceEqual(build.AsSpan(0, BootSectors * SectorSize))
            .Should().BeTrue("the boot sectors are the build's first 384 bytes");

        List<byte> file = [];
        for (int sector = build[0x0F] | build[0x10] << 8; sector != 0;)
        {
            ReadOnlySpan<byte> data = image.AsSpan(HeaderSize + (sector - 1) * SectorSize, SectorSize);
            file.AddRange(data[..data[127]]);
            sector = (data[125] & 0x03) << 8 | data[126];
        }

        int first = build.AsSpan(DosFile - AtariSdkModules.DosOrigin).CommonPrefixLength([.. file]);
        first.Should().Be(file.Count, $"the first difference is at ${DosFile + first:X4}");
        (DosFile + file.Count).Should().Be(AtariSdkModules.DosOrigin + AtariSdkModules.DosSize);
    }

    /// <summary>
    ///  The source passes the documentation lint as the editor runs it, with the OS's sources for the names it inherits.
    /// </summary>
    [TestMethod]
    public void DocumentationIsClean()
    {
        SourceAnalysis analysis = SourceAnalysis.Assemble(SourcePath(), _ => null);
        string roms = Path.GetDirectoryName(SourcePath()) ?? ".";
        SourceAnalysis os = SourceAnalysis.Assemble(Path.Join(roms, "Os.asm"), _ => null);
        SourceAnalysis xl = SourceAnalysis.Assemble(Path.Join(roms, "OsXl.asm"), _ => null);
        DocumentationResolver resolver = new(
            analysis.Documentation,
            analysis.OtherModules([os, xl]).Select(other => other.Documentation),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        List<string> problems = [.. resolver.Check()
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Message}")
            .Order()];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  A breakpoint in the source, set before the disk boots, stops the machine in the DOS it loads: where the OS
    ///  goes for DOS's menu.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheMasterDisksDosDebugsAtTheSource()
    {
        AtariDiskTests.MasterDisk();
        string disk = Path.Join(ExternalTestData.Root, "atari8-media", "810_Master_Disk_DOS_2.0s_1980_Atari.atr");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "atari800",
            ["roms"] = "sdk",
            ["sound"] = "off",
            ["controllers"] = false,
            ["diskDrive"] = "sio",
            ["disks"] = new JsonArray(disk),
            ["basicCartridge"] = "none",
            ["speed"] = "max"
        });

        string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), "Dos2", "Resident.asm"));
        string[] text = File.ReadAllLines(path);

        // The instruction after the label, with lines from 1.
        int line = Array.IndexOf(text, "DOS_ENTRY:") + 2;
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        JsonArray? frames = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray;
        JsonObject top = frames?[0] as JsonObject ?? [];
        top.Int("line").Should().Be(line);
        Path.GetFileName((top["source"] as JsonObject)?.String("path")).Should().Be("Resident.asm");
    }

    private static string SourcePath() => Path.Join(AtariSdkModules.SdkDirectory(directory: null), "Dos2.asm");

    private static byte[] Assemble()
    {
        AssemblyResult result = AtariSdkModules.AssembleDos(AtariSdkModules.SdkDirectory(directory: null));
        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }
}
