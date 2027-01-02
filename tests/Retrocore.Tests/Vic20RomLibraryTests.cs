// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The VIC-20's and the 1540's ROMs from the ROM library (<see cref="Vic20DebugTarget"/>).
/// </summary>
[TestClass]
public sealed class Vic20RomLibraryTests
{
    private const string Changed = "Roms/Commodore/Basic/Commodore.KernalStartup.asm";

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-vic20-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  An NTSC VIC-20 and a PAL one each have their own kernal, which a machine can change, as do its drives, each by its
    ///  device number.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSets()
    {
        using Vic20DebugTarget usual = Launch([]);
        usual.KernalStandard.Should().Be(VicVideoStandard.Ntsc);
        Names(usual).Should().Equal("VIC-20 vic20-ntsc");
        Starts(usual);

        using Vic20DebugTarget pal = Launch(new() { ["video"] = "pal" });
        pal.KernalStandard.Should().Be(VicVideoStandard.Pal);
        Names(pal).Should().Equal("VIC-20 vic20-pal");
        Starts(pal);

        // The other's kernal, which the machine runs, and debugs in the other's source.
        JsonObject theirs = new() { ["vic20"] = "vic20-pal" };
        using Vic20DebugTarget other = Launch(new() { ["roms"] = new JsonObject { ["sets"] = theirs } });
        other.KernalStandard.Should().Be(VicVideoStandard.Pal);
        Starts(other);

        JsonObject sets = new() { ["c1541@9"] = "c1541-03" };
        using Vic20DebugTarget drives = Launch(new()
        {
            ["roms"] = new JsonObject { ["sets"] = sets },
            ["diskUnits"] = new JsonArray(8, 9),
        });

        drives.HardwareAction("serial10", "add1540", []);
        Names(drives).Should().Equal(
            "VIC-20 vic20-ntsc",
            "1541, device 8 c1541-06",
            "1541, device 9 c1541-03",
            "1540, device 10 c1540");

        drives.HardwareAction("serial9", "removeCard", []);
        Names(drives).Should().HaveCount(3);

        static IEnumerable<string> Names(Vic20DebugTarget target) => target.RomSelections.Select(roms => $"{roms.Name} {roms.Set.Id}");
    }

    /// <summary>
    ///  A machine whose ROMs are missing doesn't start, and one that is off is there all the same, with its drives.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreNamed()
    {
        JsonObject args = new() { ["diskUnits"] = new JsonArray(8), ["diskModel"] = "1540" };
        LaunchRoms.WithPlaces(args, [new(Path: null, IsOn: false)]);
        JsonObject asked = (JsonObject)args.DeepClone();
        asked.Invoking(Vic20DebugTarget.Launch).Should().Throw<MissingRomsException>().WithMessage("*VIC-20*901486-01*901486-06.ue12*");

        LaunchRoms.AllowMissing(args);
        using Vic20DebugTarget target = Vic20DebugTarget.Launch(args);
        target.RomSelections.Select(roms => roms.Missing()).Should().HaveCount(2).And.NotContainNulls();
    }

    /// <summary>
    ///  A machine that chooses a live kernal runs what the sources build now, and each part is in its own source.
    /// </summary>
    [TestMethod]
    public void ALiveRomDebugsInItsOwnSource()
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), """
            { "sdk": "1", "name": "my-vic", "cpu": "6502", "targets": { "kernal": {
                "kind": "rom", "title": "My kernal", "fits": ["vic20/kernal"],
                "sources": [
                    { "path": "<Roms/Commodore/Vic20/Basic.asm>", "address": "$C000" },
                    { "path": "<Roms/Commodore/Vic20/Kernal.asm>", "address": "$E47C" }
                ],
                "defines": { "PAL": 1 } } } }
            """);

        string path = Path.Join(_folder, Changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Changed));
        string changed = source.Replace("**** CBM BASIC V2 ****", "**** MY BASIC V2! ****", StringComparison.Ordinal);
        changed.Should().NotBe(source);
        File.WriteAllText(path, changed);

        JsonObject chips = new() { ["vic20-pal/kernal"] = new JsonObject { ["sdk"] = "my-vic/kernal" } };
        using Vic20DebugTarget target = Launch(new()
        {
            ["video"] = "pal",
            ["roms"] = new JsonObject { ["chips"] = chips },
        });

        byte[] sdk = Vic20SdkModules.BuildRoms(VicVideoStandard.Pal).Kernal.ToArray();
        byte[] built = target.RomSelections[0].Read("kernal");
        Enumerable.Range(0, built.Length).Count(index => built[index] != sdk[index]).Should().BeInRange(1, 22, "only the title changed");

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        IDebugMemory memory = target;
        string? SourceAt(uint address) => debug.Position(memory, address)?.Chain[^1].Path;

        // The routine that prints the title is the folder's, and the rest the SDK's. BASIC's own chip isn't live, but the
        // folder's source builds it too.
        debug.Position(memory, 0xE404)?.Chain.Should().Contain(line => line.Path == Path.GetFullPath(path));
        SourceAt(0xC483).Should().StartWith(SdkModules.SdkDirectory);
        SourceAt(0xE518).Should().Be(
            Path.GetFullPath(Path.Join(SdkModules.SdkDirectory, "Roms/Commodore/Vic20/Kernal.Editor.asm")));

        target.BasicRom.Should().NotBeNull();
        Starts(target);
        target.Machine.ReadTextScreen().Should().Contain(line => line.Contains("MY BASIC V2!", StringComparison.Ordinal));
    }

    private static void Starts(Vic20DebugTarget target)
    {
        target.Boot(4);
        target.ShowsReady.Should().BeTrue(string.Join("\n", target.Machine.ReadTextScreen()));
    }

    private Vic20DebugTarget Launch(JsonObject args)
    {
        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        return Vic20DebugTarget.Launch(args);
    }
}
