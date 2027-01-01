// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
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

    /// <summary>
    ///  A source that changes after the ROM was built isn't published with the old hash.
    /// </summary>
    [TestMethod]
    public void AChangeWhileTheFormIsOpenIsRefused()
    {
        RomPublication publication = Prepare();
        File.AppendAllText(publication.Files.Single(), "\n; More.\n");
        Action save = () => publication.Save(RomPublishKind.Source, "My title", "1.0", description: null, withSource: true, Zip);
        save.Should().Throw<InvalidDataException>().WithMessage("Commands.asm has changed*");
        File.Exists(Zip).Should().BeFalse();
    }

    /// <summary>
    ///  A description that is cleared is gone from the folder too.
    /// </summary>
    [TestMethod]
    public void AClearedDescriptionIsGone()
    {
        Prepare().Save(RomPublishKind.Built, "My title", "1.09", "Says mine.", withSource: false, Zip);
        RomPublication publication = Prepare();
        publication.Target.Description.Should().Be("Says mine.");
        publication.NextVersion.Should().Be("1.10");
        publication.Save(RomPublishKind.Built, "My title", "1.01", description: null, withSource: false, Zip);
        publication = Prepare();
        publication.Target.Description.Should().BeNull();
        publication.NextVersion.Should().Be("1.02");
    }

    /// <summary>
    ///  A file from someone else can't read or write outside its own folder, or stop the library from opening.
    /// </summary>
    /// <param name="name">The name of a file in it.</param>
    /// <param name="source">What its ROM is built from.</param>
    /// <param name="size">The size its <c>retrocore.json</c> says.</param>
    [TestMethod]
    [DataRow("../outside.asm", "a.asm", 8192)]
    [DataRow("a\0b.asm", "a.asm", 8192)]
    [DataRow("", "a.asm", 8192)]
    [DataRow("retrocore.json", "a.asm", 8192)]
    [DataRow("a.asm", "a.asm", int.MaxValue)]
    [DataRow("a.asm", "{outside}", 8192)]
    [DataRow("a.asm", "../../secret.asm", 8192)]
    public void AHarmfulFileDoesNothing(string name, string source, int size)
    {
        const string Text = "    .org $E000\n    .byte 1\n";
        string secret = Path.Join(_folder, "secret.asm");
        File.WriteAllText(secret, Text);
        byte[] bytes = new byte[8192];
        bytes.AsSpan().Fill(0xFF);
        bytes[0] = 1;
        JsonObject rom = new()
        {
            ["id"] = "harmful",
            ["title"] = "Harmful",
            ["size"] = bytes.Length,
            ["sha256"] = RomKey.Of(bytes).Sha256,
            ["fits"] = new JsonArray("apple2-iie/ef"),
            ["names"] = new JsonArray(),
        };

        JsonObject target = new()
        {
            ["kind"] = "rom",
            ["fits"] = new JsonArray("apple2-iie/ef"),
            ["size"] = size,
            ["sha256"] = RomKey.Of(bytes).Sha256,
            ["sources"] = new JsonArray(source.Replace("{outside}", secret, StringComparison.Ordinal)),
        };

        Directory.CreateDirectory(Path.GetDirectoryName(Zip) ?? _folder);
        using (ZipArchive zip = ZipFile.Open(Zip, ZipArchiveMode.Create))
        {
            JsonObject targets = new() { ["firmware"] = target };
            Add(zip, RomSetFile.FileName, new JsonObject { ["roms"] = new JsonArray(rom) }.ToJsonString());
            Add(zip, RomProject.FileName, new JsonObject { ["targets"] = targets }.ToJsonString());
            if (name.Length != 0) { Add(zip, name, Text); }
            else
            {
                // Too many files, though there is nothing in most of them.
                Add(zip, "a.asm", Text);
                for (int i = 0; i < 1000; i++) { Add(zip, $"{i}.asm", ""); }
            }
        }

        RomPlace[] places = [new(Zip)];
        RomCatalog catalog = RomCatalog.With(path: null, places);
        catalog.TryGetRom("harmful", out RomEntry? found).Should().BeTrue();
        RomSurvey survey = RomSurvey.Look(catalog, places);
        survey.FoundIn(found ?? throw new AssertFailedException("It isn't in the library.")).Should().BeEmpty();
        File.Exists(Path.Join(RomPackage.Folder, "outside.asm")).Should().BeFalse();
        (RomPackage.Unpacked(Zip) is null).Should().Be(name != "a.asm", "a file that is wrong itself isn't unpacked at all");

        static void Add(ZipArchive zip, string name, string text)
        {
            using StreamWriter writer = new(zip.CreateEntry(name).Open());
            writer.Write(text);
        }
    }

    /// <summary>
    ///  The same source is used when it is in the file, so the ones above fail for what is wrong with them.
    /// </summary>
    [TestMethod]
    public void AFilesOwnSourceIsBuilt()
    {
        string folder = Path.Join(RomPackage.Folder, "any");
        Directory.CreateDirectory(folder);
        File.WriteAllText(Path.Join(folder, "a.asm"), "    .org $E000\n    .byte 1\n");
        new RomSourceResolver(folder, RomPackage.IsUnpacked(folder)).TryResolve("", Path.Join(folder, "a.asm"), out _).Should().BeTrue();
        new RomSourceResolver(folder, isConfined: true).TryResolve("", Path.Join(Mine, RomProject.FileName), out _).Should().BeFalse();
        new RomSourceResolver(folder, isConfined: false).TryResolve("", Path.Join(Mine, RomProject.FileName), out _).Should().BeTrue();
    }

    /// <summary>
    ///  An unpacked copy that someone changed is kept, and the ROM is still the one that was published.
    /// </summary>
    [TestMethod]
    public void AChangedCopyIsUnpackedAgain()
    {
        Prepare().Save(RomPublishKind.Source, "Jeremy's \u00E9", "1.0", description: null, withSource: true, Zip);
        File.ReadAllText(Path.Join(Mine, RomProject.FileName)).Should().Contain("\"Jeremy's \u00E9\"");
        string folder = RomPackage.Unpacked(Zip) ?? throw new AssertFailedException("It has no source.");
        RomPackage.Unpacked(Zip).Should().Be(folder);
        string file = Path.Join(folder, "Roms", "Apple2", "System", "Monitor", "Commands.asm");
        string before = File.ReadAllText(file);
        File.AppendAllText(file, "; Mine.\n");
        RomPackage.Unpacked(Zip).Should().Be(folder);
        File.ReadAllText(file).Should().Be(before);
        Directory.GetDirectories(RomPackage.Folder).Should().HaveCount(2);

        // Another of the SDK's would be built in place of it, and any other file is not.
        string other = Path.Join(Path.GetDirectoryName(file), "Apple2cEquates.asm");
        File.Exists(Path.Join(SdkModules.SdkDirectory, Path.GetRelativePath(folder, other))).Should().BeTrue();
        File.WriteAllText(Path.Join(folder, "notes.txt"), "Mine.");
        RomPackage.Unpacked(Zip);
        File.Exists(Path.Join(folder, "notes.txt")).Should().BeTrue();

        // However soon after one another, each changed copy is kept.
        int kept = Directory.GetDirectories(RomPackage.Folder).Length;
        for (int change = 1; change <= 50; change++)
        {
            File.WriteAllText(other, "; Mine.");
            RomPackage.Unpacked(Zip).Should().Be(folder);
            File.Exists(other).Should().BeFalse();
            Directory.GetDirectories(RomPackage.Folder).Should().HaveCount(kept + change);
        }
    }

    /// <summary>
    ///  The editor doesn't read what a published source asks for elsewhere on the computer, and does for other sources.
    /// </summary>
    [TestMethod]
    public void TheEditorRefusesFilesElsewhere()
    {
        string folder = Path.Join(Path.GetFullPath(RomPackage.Folder), "any");
        string secret = Path.Join(_folder, "secret.asm");
        RomSourceResolver.IsRefused(Path.Join(folder, "a.asm"), secret).Should().BeTrue();
        RomSourceResolver.IsRefused(Path.Join(folder, "a.asm"), Path.Join(folder, "b", "c.asm")).Should().BeFalse();
        RomSourceResolver.IsRefused(Path.Join(folder, "a.asm"), Path.Join(SdkModules.SdkDirectory, "c.asm")).Should().BeFalse();
        RomSourceResolver.IsRefused(Path.Join(Mine, "a.asm"), secret).Should().BeFalse();

        string json = """{ "sdk": "1", "name": "any", "cpu": "6502", "targets": { "a": { "machine": "apple2-iiplus", "environment": "bare", "sources": ["a.asm", "../../secret.asm"] } } }""";
        foreach ((string each, bool isOwn) in new[] { (folder, false), (Path.Join(_folder, "own", "any"), true) })
        {
            Directory.CreateDirectory(each);
            string source = Path.Join(each, "a.asm");
            File.WriteAllText(source, $"    .include \"{secret}\"\n");
            File.WriteAllText(Path.Join(each, RomProject.FileName), json);
            SourceIncludes.IncludesOf(source).Any().Should().Be(isOwn);
            ProjectSources.RootsIn(each).Any().Should().Be(isOwn);
        }
    }

    /// <summary>
    ///  The base that AppleSoft's original source is an overlay of comes from the SDK.
    /// </summary>
    [TestMethod]
    public void AnOverlaysBaseComesFromTheSdk()
    {
        RomSourceResolver resolver = new(Mine, isConfined: true);
        string from = Path.Join(SdkModules.SdkDirectory, "Roms", "Apple2", "AppleSoft", "applesoft.mac");
        resolver.TryResolve(from, "../../../Retrocore.Basic/Roms/Microsoft6502Basic/m6502.asm", out _).Should().BeTrue();
        resolver.Files.Should().BeEmpty();
    }

    private RomPublication Prepare()
    {
        RomTarget target = RomProject.In(Mine)?.Targets[0] ?? throw new AssertFailedException("It builds no ROM.");
        return RomPublication.Prepare(target, RomSurvey.Look(RomCatalog.BuiltIn, [new(Path: null)]));
    }
}
