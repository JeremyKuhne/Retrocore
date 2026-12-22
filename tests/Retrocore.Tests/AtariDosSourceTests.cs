// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text;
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

    private const int DirectorySector = 361;
    private const int EntrySize = 16;

    // Where the boot sectors run on into DOS.SYS's own first bytes, which it loads over them, and the end of DOS.SYS.
    private const int DosFile = 0x07CB;
    private const int DosEnd = 0x1AD6;

    /// <summary>
    ///  The source assembles without diagnostics to DOS as it is in memory, pinned by its SHA-256.
    /// </summary>
    [TestMethod]
    public void BuildMatchesItsDigest()
    {
        ReadOnlySpan<byte> bytes = Assemble();
        bytes.Length.Should().Be(AtariSdkModules.DosSize);
        Convert.ToHexString(SHA256.HashData(bytes))
            .Should().Be("FB245871B2F3860BDCCEFF5F4BD38A6463A7D9A18FF76241632B217171F173CC");
    }

    /// <summary>
    ///  The build is the master disk's: its boot sectors, its DOS.SYS, from the sector the boot record names, and its
    ///  DUP.SYS, a binary file with one segment and then the address to run.
    /// </summary>
    [TestMethod]
    public void BuildMatchesTheMasterDisk()
    {
        byte[] image = AtariDiskTests.MasterDisk();
        byte[] build = Assemble();
        image.AsSpan(HeaderSize, BootSectors * SectorSize).SequenceEqual(build.AsSpan(0, BootSectors * SectorSize))
            .Should().BeTrue("the boot sectors are the build's first 384 bytes");

        byte[] dos = ReadFile(image, build[0x0F] | build[0x10] << 8);
        CompareWithBuild(build, DosFile, dos);
        (DosFile + dos.Length).Should().Be(DosEnd);

        byte[] menu = ReadFile(image, FirstSector(image, "DUP     SYS"));
        int end = AtariSdkModules.DosOrigin + AtariSdkModules.DosSize;
        const int Start = AtariSdkModules.DosMenuOrigin;
        byte[] header = [0xFF, 0xFF, Start & 0xFF, Start >> 8, (byte)((end - 1) & 0xFF), (byte)((end - 1) >> 8)];
        menu.AsSpan(0, 6).ToArray().Should().Equal(header);
        CompareWithBuild(build, Start, menu.AsSpan(6, end - Start));
        menu.AsSpan(6 + end - Start).ToArray().Should().Equal([0xE0, 0x02, 0xE1, 0x02, 0x75, 0x20], "RUNAD is DUP_START");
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
    ///  Breakpoints in the source, set before the disk boots, stop the machine in the DOS it loads: where the OS goes for
    ///  DOS's menu, and then in the menu, which DOS.SYS loads.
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

        int entry = SetBreakpoint(client, "Resident.asm", "DOS_ENTRY:");
        int menu = SetBreakpoint(client, "DupMenu.asm", "DRAW_MENU:");
        client.Request("configurationDone", []);
        client.Event("stopped");
        RunTo(client, "Resident.asm", entry);
        RunTo(client, "DupMenu.asm", menu);
    }

    // Sets a breakpoint at the instruction after a label, and returns its line.
    private static int SetBreakpoint(DapTestClient client, string file, string label)
    {
        string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), "Dos2", file));

        // Lines count from 1, and the instruction is on the one after the label's.
        int line = Array.IndexOf(File.ReadAllLines(path), label) + 2;
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        return line;
    }

    private static void RunTo(DapTestClient client, string file, int line)
    {
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        JsonArray? frames = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray;
        JsonObject top = frames?[0] as JsonObject ?? [];
        top.Int("line").Should().Be(line);
        Path.GetFileName((top["source"] as JsonObject)?.String("path")).Should().Be(file);
    }

    private static string SourcePath() => Path.Join(AtariSdkModules.SdkDirectory(directory: null), "Dos2.asm");

    // The bytes of a file, followed through its sectors' links.
    private static byte[] ReadFile(byte[] image, int sector)
    {
        List<byte> file = [];
        while (sector != 0)
        {
            ReadOnlySpan<byte> data = image.AsSpan(HeaderSize + (sector - 1) * SectorSize, SectorSize);
            file.AddRange(data[..data[127]]);
            sector = (data[125] & 0x03) << 8 | data[126];
        }

        return [.. file];
    }

    // The first sector of the file the disk's directory has under a name.
    private static int FirstSector(byte[] image, string name)
    {
        for (int at = HeaderSize + (DirectorySector - 1) * SectorSize; image[at] != 0; at += EntrySize)
        {
            if (Encoding.ASCII.GetString(image, at + 5, name.Length) == name)
            {
                return image[at + 3] | image[at + 4] << 8;
            }
        }

        throw new FileNotFoundException(name);
    }

    private static void CompareWithBuild(byte[] build, int address, ReadOnlySpan<byte> file)
    {
        int first = build.AsSpan(address - AtariSdkModules.DosOrigin).CommonPrefixLength(file);
        first.Should().Be(file.Length, $"the first difference is at ${address + first:X4}");
    }

    private static byte[] Assemble()
    {
        AssemblyResult result = AtariSdkModules.AssembleDos(AtariSdkModules.SdkDirectory(directory: null));
        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }
}
