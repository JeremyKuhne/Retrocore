// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC AT's and its display adapters' ROMs from the ROM library (<see cref="AtDebugTarget"/>).
/// </summary>
[TestClass]
public sealed class AtRomLibraryTests
{
    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-at-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Retrocore's SDK builds each ROM of IBM's machines and adapters with exactly the hash the catalog gives.
    /// </summary>
    [TestMethod]
    public void TheSdkBuildsEveryKnownRom()
    {
        Func<string, byte[]> build = RomSdkBuilds.All();
        RomEntry[] roms = [.. RomCatalog.BuiltIn.Roms.Where(rom => rom.Fits.Any(fit => fit.StartsWith("ibm-")))];
        roms.Should().HaveCount(29);
        string.Join("\n", roms.Select(rom => $"{rom.Id} {RomKey.Of(build(rom.Sdk ?? ""))}"))
            .Should().Be(string.Join("\n", roms.Select(rom => $"{rom.Id} {rom.Key}")));
    }

    /// <summary>
    ///  A file with both BIOS chips' bytes fills both sockets, and an EGA's BIOS is found in the processor's order too.
    /// </summary>
    [TestMethod]
    public void AJoinedFileFillsBothSockets()
    {
        for (int version = 1; version <= 3; version++)
        {
            File.WriteAllBytes(Path.Join(_folder, $"at-{version}.bin"), PcSdkModules.BuildAt(directory: null, version).System.ToArray());
        }

        File.WriteAllBytes(Path.Join(_folder, "ega.bin"), PcSdkModules.AssembleEgaBios(PcSdkModules.RomDirectory).Sections[0].Bytes.ToArray());
        RomFolderSource source = new(_folder, RomScanner.BuiltIn);
        foreach (RomEntry rom in RomCatalog.BuiltIn.Roms.Where(rom => rom.Readings.Count != 0 && rom.Fits.Any(fit => fit.StartsWith("ibm-"))))
        {
            RomFound? found = source.Find(rom);
            found.Should().NotBeNull($"{rom.Id} is in a file there, of {string.Join(" ", Directory.GetFiles(_folder).Select(file => RomKey.Of(File.ReadAllBytes(file))))}");
            RomKey.Of(found.Read()).Should().Be(rom.Key);
        }

        MachineSession.KnownRoms(_folder).Should().Be(7, "each joined file has two");
    }

    /// <summary>
    ///  An AT has the BIOS for its speed unless its configuration says another, and its display adapter's ROM.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSets()
    {
        Names([]).Should().Equal("IBM PC AT ibm-at-850610", "Color/Graphics Adapter ibm-cga");
        Names(new() { ["processorMegahertz"] = 8, ["displayAdapter"] = "ega" })
            .Should().Equal("IBM PC AT ibm-at-851115", "Enhanced Graphics Adapter ibm-ega");

        Names(new() { ["displayAdapter"] = "vga" }).Should().Contain("VGA ibm-vga");
        Names(new() { ["displayAdapter"] = "mda" }).Should().Contain("Monochrome Display Adapter ibm-cga");
        Names(new() { ["model"] = "clone286" }).Should().BeEmpty();
        Names(new() { ["roms"] = "sdk" }).Should().BeEmpty();

        JsonObject sets = new() { ["ibm-at"] = "ibm-at-840110" };
        using AtDebugTarget first = Launch(new() { ["roms"] = new JsonObject { ["sets"] = sets } });
        first.Hardware().First(row => row.Id == "rom").Value.Should().Be("BIOS 01/10/84");
    }

    /// <summary>
    ///  A target's checksum is at an address of the two chips' 64K, and no other.
    /// </summary>
    /// <param name="socket">The socket the target is for.</param>
    /// <param name="checksum">The address.</param>
    /// <param name="isOne">Whether it is one of them.</param>
    [TestMethod]
    [DataRow("even", "$EFFFF", false)]
    [DataRow("even", "$F0000", true)]
    [DataRow("even", "$FFFFF", true)]
    [DataRow("odd", "$F0000", true)]
    [DataRow("odd", "$FFFFF", true)]
    [DataRow("odd", "$100000", false)]
    public void AChecksumIsOneOfTheChipsAddresses(string socket, string checksum, bool isOne)
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), $$"""
            { "sdk": "1", "name": "my-at", "cpu": "80286", "targets": {
              "rom": { "kind": "rom", "fits": ["ibm-at/{{socket}}"], "checksum": "{{checksum}}", "sources": ["Rom.asm"] } } }
            """);

        (RomProject.In(_folder) is { Problem: null }).Should().Be(isOne);
    }

    /// <summary>
    ///  A machine whose BIOS chips are live runs what the sources build now, with the sum the BIOS checks, and debugs in the
    ///  folder's source.
    /// </summary>
    [TestMethod]
    public void ALiveBiosStartsAndDebugsInItsOwnSource()
    {
        const string Sources = """
            "sources": [{ "path": "<Roms/Pc/AtBios/AtBios.asm>", "address": "$F0000" }, { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }],
            "defines": { "VERSION": 3 }, "cpu": "80286", "checksum": "$FFFFF"
            """;

        File.WriteAllText(Path.Join(_folder, RomProject.FileName), $$"""
            { "sdk": "1", "name": "my-at", "cpu": "8088", "targets": {
              "even": { "kind": "rom", "fits": ["ibm-at/even"], {{Sources}} },
              "odd": { "kind": "rom", "fits": ["ibm-at/odd"], {{Sources}} } } }
            """);

        const string Changed = "Roms/Pc/Basic/Start.asm";
        string path = Path.Join(_folder, Changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Changed));
        File.WriteAllText(path, source.Replace("The IBM Personal Computer Basic", "My Own  Personal Computer BASIC", StringComparison.Ordinal));

        JsonObject chips = new()
        {
            ["ibm-at-8/even"] = new JsonObject { ["sdk"] = "my-at/even" },
            ["ibm-at-8/odd"] = new JsonObject { ["sdk"] = "my-at/odd" },
        };

        JsonObject args = new()
        {
            ["model"] = "5170",
            ["roms"] = new JsonObject { ["chips"] = chips },
            ["ramKilobytes"] = 256,
            ["processorMegahertz"] = 8,
        };

        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        using AtDebugTarget target = AtDebugTarget.Launch(args);
        target.RomSelections[0].Missing().Should().BeNull();
        byte[] bios = [.. Enumerable.Range(0xF_0000, 0x1_0000).Select(address => target.Peek((uint)address))];
        (bios.Sum(value => value) & 0xFF).Should().Be(0);

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        IDebugMemory memory = target;
        uint title = 0xF_0000 + (uint)bios.AsSpan().IndexOf("My Own  Personal"u8);
        (debug.Position(memory, title)?.Chain[^1].Path).Should().Be(Path.GetFullPath(path));

        // BASIC starts when there is no disk.
        target.PassMemoryTest();
        string screen = "";
        for (int second = 0; second < 40 && !screen.Contains("My Own", StringComparison.Ordinal); second++)
        {
            target.RunCycles(8_000_000);
            screen = string.Concat(Enumerable.Range(0, 2000).Select(index => (char)Math.Max((byte)' ', target.Peek((uint)(0xB_8000 + (index * 2))))));
        }

        screen.Should().Contain("My Own  Personal Computer BASIC");
    }

    private static IEnumerable<string> Names(JsonObject options)
    {
        using AtDebugTarget target = Launch(options);
        return [.. target.RomSelections.Select(roms => $"{roms.Name} {roms.Set.Id}")];
    }

    private static AtDebugTarget Launch(JsonObject options)
    {
        if (!options.ContainsKey("model")) { options["model"] = "5170"; }
        return AtDebugTarget.Launch(options);
    }
}
