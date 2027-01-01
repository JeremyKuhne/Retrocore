// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;

namespace Retrocore.Tests;

/// <summary>
///  Publishing a ROM that an SDK folder builds, and using what was published.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class RomPublicationTests
{
    private const string Project = """
        {
          // Kept.
          "sdk": "1", "name": "mine", "cpu": "6502",
          "targets": {
            "firmware": {
              "kind": "rom",
              "fits": ["apple2-iie/ef"],
              "sources": [
                "<Roms/Apple2/AppleSoft/AppleSoft.asm>",
                { "path": "<Roms/Apple2/System/Monitor.asm>", "address": "$F800" }, // So is this.
              ],
              "defines": { "ENHNCD": 1, "ENHANCED": 1, "MONITOR": 2 }
            }
          }
        }
        """;

    private readonly string _unpacked = RomPackage.Folder;
    private string _folder = "";

    /// <summary>
    ///  Makes an SDK folder with one changed file.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Directory.CreateTempSubdirectory("retrocore-publish-").FullName;
        RomPackage.Folder = Path.Join(_folder, "unpacked");
        string name = Path.Join("Roms", "Apple2", "System", "Monitor", "Commands.asm");
        string changed = Path.Join(Mine, name);
        Directory.CreateDirectory(Path.GetDirectoryName(changed) ?? Mine);
        string source = SdkFiles.ReadAllText(Path.Join(SdkModules.SdkDirectory, name));
        File.WriteAllText(changed, source.Replace("\"Apple //e\"", "\"My II //e\"", StringComparison.Ordinal));
        File.WriteAllText(Path.Join(Mine, RomProject.FileName), Project);
    }

    /// <summary>
    ///  Deletes it.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        RomPackage.Folder = _unpacked;
        Directory.Delete(_folder, recursive: true);
    }

    private string Mine => Path.Join(_folder, "mine");

    private string Zip => Path.Join(_folder, "out", "mine-1.0.zip");

    /// <summary>
    ///  Each way of publishing gives a file that another person's machine runs the same ROM from, with its source where
    ///  the file has it.
    /// </summary>
    /// <param name="kind">What it is published as.</param>
    /// <param name="withSource">Whether a patch has its source.</param>
    [TestMethod]
    [DataRow((int)RomPublishKind.Patch, true)]
    [DataRow((int)RomPublishKind.Patch, false)]
    [DataRow((int)RomPublishKind.Built, false)]
    [DataRow((int)RomPublishKind.Source, false)]
    public void APublishedRomRuns(int kind, bool withSource)
    {
        RomPublishKind way = (RomPublishKind)kind;
        RomPublication publication = Prepare();
        publication.Changed.Should().Be(5, "the title has five other letters");
        publication.Patch?.BaseId.Should().Be("342-0303-A");
        publication.Files.Should().ContainSingle().Which.Should().EndWith("Commands.asm");
        byte[] built = publication.Target.Build().Bytes;
        publication.Save(way, "My title", "1.0", "Says mine.", withSource, Zip);

        using (ZipArchive zip = ZipFile.OpenRead(Zip))
        {
            string[] expected = way == RomPublishKind.Built
                ? ["roms.retrocore", "mine-1.0.rom"]
                : way == RomPublishKind.Source || withSource
                    ? ["roms.retrocore", "retrocore.json", "Roms/Apple2/System/Monitor/Commands.asm"]
                    : ["roms.retrocore"];

            zip.Entries.Select(entry => entry.FullName).Should().Equal(expected);
        }

        JsonObject roms = new() { ["chips"] = new JsonObject { ["apple2-iie-enhanced/ef"] = "mine-1.0" } };
        JsonObject args = new() { ["model"] = "iie-enhanced", ["roms"] = roms };
        LaunchRoms.WithPlaces(args, [new(Zip), new(Path: null)]);
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        RomChip chip = target.RomSelections[0].Chips.Single(chip => chip.Socket.Id == "ef");
        chip.Rom?.Title.Should().Be("My title");
        target.RomSelections[0].Read("ef").Should().Equal(built);
        chip.Found?.Sources.Count.Should().Be(way == RomPublishKind.Source || withSource ? 2 : 0);
    }

    /// <summary>
    ///  The folder's file is given what was published, and keeps its comments. The next version follows from it.
    /// </summary>
    [TestMethod]
    public void TheFolderSaysWhatWasPublished()
    {
        RomPublication publication = Prepare();
        publication.NextVersion.Should().Be("1.0");
        publication.Save(RomPublishKind.Patch, "My \"title\"", "1.9", description: null, withSource: true, Zip);
        string text = File.ReadAllText(Path.Join(Mine, RomProject.FileName));
        text.Should().Contain("// Kept.").And.Contain("// So is this.").And.Contain("\n      \"version\": \"1.9\",");
        RomProject.In(Mine)?.Problem.Should().BeNull();
        publication = Prepare();
        publication.Target.Title.Should().Be("My \"title\"");
        publication.Target.Key.Should().Be(RomKey.Of(publication.Target.Build().Bytes));
        publication.NextVersion.Should().Be("1.10");
        publication.Save(RomPublishKind.Patch, "Another", "2.0", "More.", withSource: true, Zip);
        RomProject.In(Mine)?.Targets[0].Version.Should().Be("2.0");
    }

    /// <summary>
    ///  A patch whose original isn't in any place says so, and names it.
    /// </summary>
    [TestMethod]
    public void APatchNeedsItsOriginal()
    {
        Prepare().Save(RomPublishKind.Patch, "My title", "1.0", description: null, withSource: false, Zip);
        RomPlace[] places = [new(Zip)];
        RomCatalog catalog = RomCatalog.With(path: null, places);
        JsonObject roms = new() { ["chips"] = new JsonObject { ["apple2-iie-enhanced/ef"] = "mine-1.0" } };
        RomSelector selector = new(catalog, roms, [new RomFolderSource(Zip, RomScanner.BuiltIn)]);
        selector.Select("apple2-iie-enhanced").Missing().Should().Contain("mine-1.0").And.Contain("patch for 342-0303-A");
    }

    private RomPublication Prepare()
    {
        RomTarget target = RomProject.In(Mine)?.Targets[0] ?? throw new AssertFailedException("It builds no ROM.");
        return RomPublication.Prepare(target, RomSurvey.Look(RomCatalog.BuiltIn, [new(Path: null)]));
    }
}
