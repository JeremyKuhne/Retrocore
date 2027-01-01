// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The Commodore 64's, 1541's and 1581's ROMs from the ROM library (<see cref="C64DebugTarget"/>).
/// </summary>
[TestClass]
public sealed class C64RomLibraryTests
{
    private const string Live = "my-64/kernal";
    private const string Changed = "Roms/Commodore/C64/Basic.asm";

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-c64-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Retrocore's SDK builds each ROM of the 64 and its drives with exactly the hash the catalog gives.
    /// </summary>
    [TestMethod]
    public void TheSdkBuildsEveryKnownRom()
    {
        Func<string, byte[]> build = RomSdkBuilds.All();
        RomEntry[] roms = [.. RomCatalog.BuiltIn.Roms.Where(rom => rom.Fits.Any(fit => fit.StartsWith("c64/") || fit.StartsWith("c15")))];
        roms.Should().HaveCount(13);
        string.Join("\n", roms.Select(rom => $"{rom.Id} {RomKey.Of(build(rom.Sdk ?? ""))}"))
            .Should().Be(string.Join("\n", roms.Select(rom => $"{rom.Id} {rom.Key}")));
    }

    /// <summary>
    ///  A 64 has the last kernal unless its configuration says another, as do its drives, each by its device number.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSets()
    {
        using C64DebugTarget usual = Launch([]);
        usual.KernalRevision.Should().Be(3);
        Names(usual).Should().Equal("Commodore 64 c64-3");

        using C64DebugTarget asked = Launch(new() { ["kernal"] = 1 });
        asked.KernalRevision.Should().Be(1);
        Names(asked).Should().Equal("Commodore 64 c64-1");

        JsonObject sets = new() { ["c64"] = "c64-2", ["c1541@9"] = "c1541-03" };
        using C64DebugTarget chosen = Launch(new()
        {
            ["roms"] = new JsonObject { ["sets"] = sets },
            ["diskUnits"] = new JsonArray(8, 9),
        });

        chosen.HardwareAction("serial10", "add1581", []);
        chosen.KernalRevision.Should().Be(2);
        Names(chosen).Should().Equal("Commodore 64 c64-2", "1541, device 8 c1541-06", "1541, device 9 c1541-03", "1581, device 10 c1581-02");
        chosen.HardwareAction("serial9", "removeCard", []);
        Names(chosen).Should().HaveCount(3);

        // One chip alone, whose BASIC is the kernal's that it is.
        JsonObject chips = new() { ["c64/kernal"] = "901227-01" };
        using C64DebugTarget changed = Launch(new() { ["roms"] = new JsonObject { ["chips"] = chips } });
        changed.KernalRevision.Should().Be(1);

        // A file says itself which it is.
        string first = Path.Join(_folder, "kernal.bin");
        File.WriteAllBytes(first, C64SdkModules.BuildRoms(1).Kernal.ToArray());
        JsonObject files = new() { ["c64/kernal"] = new JsonObject { ["file"] = first } };
        using C64DebugTarget own = Launch(new() { ["roms"] = new JsonObject { ["chips"] = files } });
        own.KernalRevision.Should().Be(1);
        own.HasBasicSource.Should().BeTrue();

        static IEnumerable<string> Names(C64DebugTarget target) => target.RomSelections.Select(roms => $"{roms.Name} {roms.Set.Id}");
    }

    /// <summary>
    ///  A drive whose ROMs are missing isn't connected, unless the machine was saved with it.
    /// </summary>
    [TestMethod]
    public void ADriveWithNoRomsSaysSo()
    {
        JsonObject file = new() { ["file"] = Path.Join(_folder, "gone.bin") };
        JsonObject chips = new() { ["c1541@8/e000"] = file };
        using C64DebugTarget target = Launch(new() { ["roms"] = new JsonObject { ["chips"] = chips } });
        target.Invoking(each => each.HardwareAction("serial8", "add1541", []))
            .Should().Throw<MissingRomsException>().WithMessage("*1541, device 8*gone*");

        target.RestoreCards(new JsonObject { ["8"] = "1541" }).Should().ContainSingle().Which.Should().Contain("gone");
        target.RomSelections.Should().HaveCount(2);
    }

    /// <summary>
    ///  A machine that chooses a live kernal runs what the sources build now: BASIC's part of the chip and the kernal's,
    ///  each in its own source in the debugger.
    /// </summary>
    [TestMethod]
    public void ALiveRomDebugsInItsOwnSource()
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), """
            { "sdk": "1", "name": "my-64", "cpu": "6502", "targets": { "kernal": {
                "kind": "rom", "title": "My kernal", "fits": ["c64/kernal"],
                "sources": [
                    { "path": "<Roms/Commodore/C64/Basic.asm>", "address": "$A000" },
                    { "path": "<Roms/Commodore/C64/Kernal.asm>", "address": "$E4B7" }
                ],
                "defines": { "REVISION": 3 } } } }
            """);

        string path = Path.Join(_folder, Changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Changed));
        File.WriteAllText(path, source.Replace("**** COMMODORE 64 BASIC V2 ****", "****  MY OWN 64, BASIC V2  ****", StringComparison.Ordinal));

        JsonObject chips = new() { ["c64/kernal"] = new JsonObject { ["sdk"] = Live } };
        using C64DebugTarget target = Launch(new() { ["roms"] = new JsonObject { ["chips"] = chips } });
        byte[] sdk = C64SdkModules.BuildRoms(3).Kernal.ToArray();
        byte[] built = target.RomSelections[0].Read("kernal");
        Enumerable.Range(0, built.Length).Count(index => built[index] != sdk[index]).Should().BeInRange(1, 31, "only the title changed");

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        C64Machine machine = target.Machine;
        machine.Run(3_000_000);
        IDebugMemory memory = target;
        string? SourceAt(uint address) => debug.Position(memory, address)?.Chain[^1].Path;

        // The routine that prints the title is the folder's, and the screen editor's start the SDK's.
        SourceAt(0xE422).Should().Be(Path.GetFullPath(path));
        SourceAt(0xE518).Should().Be(
            Path.GetFullPath(Path.Join(SdkModules.SdkDirectory, "Roms/Commodore/C64/Kernal.Editor.asm")));

        // BASIC's own chip isn't live, but the folder's Basic.asm builds it too.
        SourceAt(0xA483).Should().Be(Path.GetFullPath(path));

        // BASIC's own thread takes its names from the folder's source.
        target.HasBasicSource.Should().BeTrue();

        // Published as a patch of Commodore's, another person's machine has the same one.
        string usual = RomPackage.Folder;
        string zip = Path.Join(_folder, "out", "my-64-1.0.zip");
        RomPackage.Folder = Path.Join(_folder, "unpacked");
        try
        {
            RomTarget mine = RomProject.In(_folder)?.Targets[0] ?? throw new AssertFailedException("It builds no ROM.");
            RomPublication publication = RomPublication.Prepare(mine, RomSurvey.Look(RomCatalog.BuiltIn, [new(Path: null)]));
            publication.Patch?.BaseId.Should().Be("901227-03");
            publication.Save(RomPublishKind.Patch, "My kernal", "1.0", description: null, withSource: true, zip);

            JsonObject published = new() { ["c64/kernal"] = "my-64-1.0" };
            JsonObject args = new() { ["roms"] = new JsonObject { ["chips"] = published } };
            LaunchRoms.WithPlaces(args, [new(zip), new(Path: null)]);
            using C64DebugTarget other = C64DebugTarget.Launch(args);
            other.RomSelections[0].Read("kernal").Should().Equal(built);
            other.KernalRevision.Should().Be(3);
        }
        finally
        {
            RomPackage.Folder = usual;
        }
    }

    private C64DebugTarget Launch(JsonObject args)
    {
        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        return C64DebugTarget.Launch(args);
    }
}
