// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The Commodore 128's and the 1571's ROMs from the ROM library (<see cref="C128DebugTarget"/>).
/// </summary>
[TestClass]
public sealed class C128RomLibraryTests
{
    private const string Roms = "Roms/Commodore/C128/";

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-c128-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A 128 has 1986's ROMs unless its configuration says another set, as do its drives, each by its device number.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSets()
    {
        using C128DebugTarget usual = Launch([]);
        (usual.BasicRevision, usual.KernalRevision).Should().Be((4, 5));
        Names(usual).Should().Equal("Commodore 128 c128-1986");
        Starts(usual);

        using C128DebugTarget asked = Launch(new() { ["romYear"] = 1985 });
        (asked.BasicRevision, asked.KernalRevision).Should().Be((2, 3));
        Names(asked).Should().Equal("Commodore 128 c128-1985");
        Starts(asked);

        JsonObject roms = new()
        {
            ["sets"] = new JsonObject { ["c1571@9"] = "c1571-03" },
            ["chips"] = new JsonObject { ["c128/kernal"] = "318020-03" },
        };

        using C128DebugTarget chosen = Launch(new() { ["roms"] = roms, ["diskUnits"] = new JsonArray(8, 9) });
        chosen.HardwareAction("serial10", "add1581", []);
        chosen.HardwareAction("serial11", "add1541", []);
        (chosen.BasicRevision, chosen.KernalRevision).Should().Be((4, 3));
        Names(chosen).Should().Equal(
            "Commodore 128 c128-1986",
            "1571, device 8 c1571-05",
            "1571, device 9 c1571-03",
            "1581, device 10 c1581-02",
            "1541, device 11 c1541-06");

        // The two years' chips each debug in their own source.
        DebugInfo debug = new();
        chosen.AddSdkModules(debug, directory: null);
        Starts(chosen);
        Path.GetFileName(debug.Position(chosen, 0xE000)?.Chain[^1].Path).Should().Be("Kernal.asm");

        // BASIC's two chips can be of different years.
        JsonObject mixedRoms = new() { ["chips"] = new JsonObject { ["c128/basic-high"] = "318019-02" } };
        using C128DebugTarget mixed = Launch(new() { ["roms"] = mixedRoms });
        (mixed.BasicLowRevision, mixed.BasicRevision).Should().Be((4, 2));
        DebugInfo mixedDebug = new();
        mixed.AddSdkModules(mixedDebug, directory: null);
        Starts(mixed);
        Path.GetFileName(mixedDebug.Position(mixed, 0x4023)?.Chain[^1].Path).Should().Be("Basic7.Interpreter.asm");
        Path.GetFileName(mixedDebug.Position(mixed, 0x8003)?.Chain[^1].Path).Should().StartWith("Basic7.").And.EndWith(".asm");

        static IEnumerable<string> Names(C128DebugTarget target) => target.RomSelections.Select(roms => $"{roms.Name} {roms.Set.Id}");
    }

    /// <summary>
    ///  A machine whose ROMs are missing doesn't start, and one that is off is there all the same, with its drives.
    /// </summary>
    [TestMethod]
    [Timeout(60_000)]
    public void MissingRomsAreNamed()
    {
        JsonObject args = new() { ["diskUnits"] = new JsonArray(8) };
        LaunchRoms.WithPlaces(args, [new(Path: null, IsOn: false)]);
        JsonObject asked = (JsonObject)args.DeepClone();
        asked.Invoking(C128DebugTarget.Launch).Should().Throw<MissingRomsException>().WithMessage("*Commodore 128*318018-04*251913-01*");

        LaunchRoms.AllowMissing(args);
        using C128DebugTarget target = C128DebugTarget.Launch(args);
        target.RomSelections.Select(roms => roms.Missing()).Should().HaveCount(2).And.NotContainNulls();
    }

    /// <summary>
    ///  The kernal's chip has a program for the Z80 too, and C64 mode's is in two places. Both build as they are, and with a
    ///  change each part debugs in its own source.
    /// </summary>
    [TestMethod]
    public void ALiveRomDebugsInItsOwnSource()
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), """
            { "sdk": "1", "name": "my-128", "cpu": "6502", "targets": {
              "kernal": {
                "kind": "rom", "title": "My kernal", "fits": ["c128/kernal"],
                "sources": [
                    { "path": "<Roms/Commodore/C128/ScreenEditor.asm>", "address": "$C000" },
                    { "path": "<Roms/Commodore/C128/Z80Bios.asm>", "cpu": "z80", "place": "$D000" },
                    { "path": "<Roms/Commodore/C128/Kernal.asm>", "address": "$E000" }
                ],
                "defines": { "REVISION": 5 } },
              "low": {
                "kind": "rom", "title": "My BASIC", "fits": ["c128/basic-low"],
                "sources": [{ "path": "<Roms/Commodore/C128/Basic7.asm>", "address": "$4000" }],
                "defines": { "REVISION": 4 } },
              "c64": {
                "kind": "rom", "title": "My C64 mode", "fits": ["c128/c64"],
                "sources": [
                    { "path": "<Roms/Commodore/C64/Basic.asm>", "address": "$A000" },
                    { "path": "<Roms/Commodore/C64/Kernal.asm>", "address": "$E4B7" }
                ],
                "defines": { "REVISION": 3 } } } }
            """);

        RomProject project = RomProject.In(_folder) ?? throw new AssertFailedException("It builds no ROM.");
        project.Problem.Should().BeNull();
        C128Roms sdk = C128SdkModules.BuildRoms();
        foreach ((RomTarget target, byte[] chip) in project.Targets.Zip([sdk.Kernal.ToArray(), sdk.BasicLow.ToArray(), sdk.C64.ToArray()]))
        {
            target.Build().Bytes.Should().Equal(chip, target.Name);
        }

        string bios = Change(Roms + "Z80Bios.asm", "\n.org $0000", "\n; Mine.\n.org $0000");
        string basic = Change(Roms + "Basic7.Interpreter.asm", "COMMODORE BASIC V7.0", "MY OWN 128 BASIC 7.0");
        string sixtyFour = Change("Roms/Commodore/C64/Basic.asm", "**** COMMODORE 64 BASIC V2 ****", "****  MY OWN 64, BASIC V2  ****");
        JsonObject chips = new()
        {
            ["c128/kernal"] = new JsonObject { ["sdk"] = "my-128/kernal" },
            ["c128/basic-low"] = new JsonObject { ["sdk"] = "my-128/low" },
            ["c128/c64"] = new JsonObject { ["sdk"] = "my-128/c64" },
        };

        using C128DebugTarget machine = Launch(new() { ["roms"] = new JsonObject { ["chips"] = chips } });
        DebugInfo debug = new();
        machine.AddSdkModules(debug, directory: null);
        ComesFirst(C128Z80MemoryArea.Bios, bios).Should().BeTrue();
        ComesFirst(C128MemoryArea.C64Basic, sixtyFour).Should().BeTrue();
        ComesFirst(C128MemoryArea.C64Kernal, sixtyFour).Should().BeTrue();

        // BASIC's start is the folder's, and the monitor and the kernal the SDK's.
        Starts(machine);
        machine.BasicRom.Should().NotBeNull();
        SourceAt(0x4023).Should().Be(basic);
        Path.GetFileName(SourceAt(0xB000)).Should().Be("MachineLanguageMonitor.asm");
        Path.GetFileName(SourceAt(0xC000)).Should().Be("ScreenEditor.asm");
        Path.GetFileName(SourceAt(0xE000)).Should().Be("Kernal.asm");

        // Whether the first source for an area has a file, whatever is mapped there now.
        bool ComesFirst(Enum area, string path) =>
            debug.Modules.First(module => Equals(module.Area, area)) is { } first
                && Enumerable.Range(0, 3000).Any(line => first.Entries(path, line).Any());

        string? SourceAt(uint address) => debug.Position(machine, address)?.Chain[^1].Path;
    }

    /// <summary>
    ///  A source's place is where its own first byte goes, whatever its .org leaves before that. One with no bytes is named.
    /// </summary>
    [TestMethod]
    public void APlaceIsOfTheFirstByte()
    {
        string path = Path.Join(_folder, "mine.asm");
        File.WriteAllText(path, ".cpu Z80\n.org $0100\n    nop\n    .byte $12\n");
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), """
            { "sdk": "1", "name": "my-128", "cpu": "z80", "targets": { "kernal": {
                "kind": "rom", "title": "My kernal", "fits": ["c128/kernal"],
                "sources": [{ "path": "mine.asm", "place": "$D000" }] } } }
            """);

        RomTarget target = RomProject.In(_folder)?.Targets[0] ?? throw new AssertFailedException("It builds no ROM.");
        target.Build().Bytes.AsSpan(0x0FFF, 4).ToArray().Should().Equal(0xFF, 0x00, 0x12, 0x00);

        File.WriteAllText(path, ".cpu Z80\n; Nothing.\n");
        target.Invoking(mine => mine.Build()).Should().Throw<InvalidDataException>().WithMessage("mine.asm has no bytes.");
    }

    private string Change(string file, string from, string to)
    {
        string path = Path.Join(_folder, file);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, file)).ReplaceLineEndings("\n");
        string changed = source.Replace(from, to, StringComparison.Ordinal);
        changed.Should().NotBe(source);
        File.WriteAllText(path, changed);
        return Path.GetFullPath(path);
    }

    private static void Starts(C128DebugTarget target)
    {
        // It looks for a disk to start from on device 8 first.
        for (int tries = 0; tries < 8 && !IsReady(); tries++) { target.Boot(2); }
        IsReady().Should().BeTrue(string.Join("\n", target.Machine.ReadTextScreen()));

        bool IsReady() => target.Machine.ReadTextScreen().Any(line => line.TrimEnd() == "READY.");
    }

    private C128DebugTarget Launch(JsonObject args)
    {
        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        return C128DebugTarget.Launch(args);
    }
}
