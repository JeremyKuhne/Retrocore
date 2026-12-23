// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Debug.Language;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="MediaImages"/>: what the editor's Disk Images view asks of the language server.
/// </summary>
[TestClass]
public partial class MediaImagesTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-images-").FullName;
    private readonly MediaImages _images = new();

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        _images.Dispose();
        Directory.Delete(_folder, recursive: true);
    }

    /// <summary>
    ///  An image opens with its volume, whose files are listed and shown.
    /// </summary>
    [TestMethod]
    public void OpensListsAndShows()
    {
        string disk = Disk();
        JsonObject opened = _images.Open(new() { ["path"] = disk });
        ((string?)opened["name"]).Should().Be("games.dsk");
        ((string?)opened["readings"]?[0]?["volumes"]?[0]?["fileSystem"]).Should().Be("DOS 3.3");
        ((int?)opened["readings"]?[0]?["volumes"]?[0]?["number"]).Should().Be(1);

        JsonArray? files = _images.List(new() { ["path"] = disk })["files"]?.AsArray();
        (files?.Select(file => (string?)file?["name"])).Should().Equal("MAZE", "NOTES", "A/B");

        ((string?)View(disk, "NOTES", show: null)["text"]).Should().Be("HELLO\n");
        ((string?)View(disk, "NOTES", "bytes")["text"]).Should().StartWith("0000  C8 C5 CC CC CF 8D");
        ((string?)View(disk, "MAZE", "code")["text"]).Should().StartWith("2000");

        byte[] program = BasicProgram.Parse("10 HOME\n", BasicDialect.AppleSoft).Program?.ToImage() ?? [];
        File.WriteAllBytes(disk, DosDisk.Create(new byte[3 * 16 * 256], [DosFile.AppleSoft("HELLO", program)], 16));
        JsonObject listing = View(disk, "HELLO", show: null);
        ((string?)listing["dialect"]).Should().Be("applesoft");
        ((string?)listing["text"]).Should().Contain("HOME");
    }

    /// <summary>
    ///  An image that is written again reads again.
    /// </summary>
    [TestMethod]
    public void AChangedImageIsReadAgain()
    {
        string disk = Disk();
        ((string?)_images.Open(new() { ["path"] = disk })["readings"]?[0]?["format"]).Should().Be("DOS order");
        File.WriteAllBytes(disk, new byte[100]);
        (_images.Open(new() { ["path"] = disk })["readings"]?[0]?["volumes"]?.AsArray().Count).Should().Be(0);
        _images.Close(new() { ["path"] = disk })["changed"]?.AsArray().Should().BeEmpty();
        File.Delete(disk);
        Action gone = () => _images.Open(new() { ["path"] = disk });
        gone.Should().Throw<FileNotFoundException>();
    }

    /// <summary>
    ///  Files are copied as they are stored, or as text; and nothing is copied while a name is taken and there is no
    ///  answer about it.
    /// </summary>
    [TestMethod]
    public void CopiesOut()
    {
        string disk = Disk();
        string output = Path.Join(_folder, "out");
        JsonObject notes = new() { ["file"] = "NOTES" };
        JsonObject all = _images.Copy(Request(disk, output));
        Names(all["copies"]).Should().Equal("MAZE#062000", "NOTES#040000", "A%2FB#FC0801");
        JsonObject request = Request(disk, output);
        request["readable"] = true;
        request["sources"]?[0]?["files"] = new JsonArray(notes);
        Names(_images.Copy(request)["copies"]).Should().Equal("NOTES.txt");

        JsonObject taken = _images.Copy(request);
        Names(taken["taken"]).Should().Equal("NOTES.txt");
        taken.ContainsKey("copies").Should().BeFalse();
        request["taken"] = "keepBoth";
        Names(_images.Copy(request)["copies"]).Should().Equal("NOTES (2).txt");
        request["taken"] = "skip";
        ((int?)_images.Copy(request)["skipped"]).Should().Be(1);
        request["taken"] = "replace";
        Names(_images.Copy(request)["copies"]).Should().Equal("NOTES.txt");
    }

    /// <summary>
    ///  Files of one name from two images are kept apart, and are not taken for ones that were there.
    /// </summary>
    [TestMethod]
    public void TwoImagesAreOneCopy()
    {
        string disk = Disk();
        string other = Path.Join(_folder, "other.dsk");
        File.Copy(disk, other);
        JsonObject request = Request(disk, Path.Join(_folder, "out"));
        JsonNode source = new JsonObject { ["path"] = other };
        request["sources"]?.AsArray().Add(source);
        Names(_images.Copy(request)["copies"]).Should().HaveCount(6).And.OnlyHaveUniqueItems();
    }

    /// <summary>
    ///  A Commodore 64's program, whose BASIC goes by the PET's name, says that name too.
    /// </summary>
    [TestMethod]
    public void ACommodoreListingSaysItsBasic()
    {
        string path = Path.Join(_folder, "games.d64");
        byte[] blank = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "commodore"), ".d64");
        IEditableVolume volume = MediaRecognizer.Read(blank, ".d64")[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;
        byte[] program = BasicProgram.Parse("10 PRINT\n", PetBasicDialect.C64).Program?.ToImage(0x0801) ?? [];
        File.WriteAllBytes(path, volume.Write("GAME", [0x01, 0x08, .. program], new("PRG")));
        ((string?)View(path, "GAME", show: null)["dialect"]).Should().Be("cbmbasic");
    }

    /// <summary>
    ///  A trial leaves no folder behind.
    /// </summary>
    [TestMethod]
    public void AskingAboutNamesWritesNothing()
    {
        string disk = Disk();
        string output = Path.Join(_folder, "out");
        Directory.CreateDirectory(output);
        File.WriteAllText(Path.Join(output, "MAZE#062000"), "mine");
        Names(_images.Copy(Request(disk, output))["taken"]).Should().Equal("MAZE#062000");
        Directory.GetFileSystemEntries(output).Should().ContainSingle();
        File.ReadAllText(Path.Join(output, "MAZE#062000")).Should().Be("mine");
    }

    /// <summary>
    ///  A volume, file or image that is not there fails the request, with its name.
    /// </summary>
    [TestMethod]
    public void WhatIsNotThereFails()
    {
        string disk = Disk();
        Action volume = () => _images.List(new()
        {
            ["path"] = disk,
            ["volume"] = 2
        });

        volume.Should().Throw<ArgumentException>().WithMessage("games.dsk has no volume 2.");
        Action file = () => View(disk, "LOST", show: null);
        file.Should().Throw<FileNotFoundException>().WithMessage("There is no LOST there now.");
        Action image = () => _images.Open([]);
        image.Should().Throw<ArgumentException>().WithMessage("No image is given.");
    }

    private string Disk()
    {
        string path = Path.Join(_folder, "games.dsk");
        File.WriteAllBytes(path, MediaVolumeTests.Dos());
        return path;
    }

    private JsonObject View(string disk, string file, string? show) =>
        _images.View(new()
        {
            ["path"] = disk,
            ["volume"] = 1,
            ["directory"] = "",
            ["file"] = file,
            ["show"] = show
        });

    private static JsonObject Request(string disk, string folder) => new()
    {
        ["sources"] = new JsonArray(new JsonObject { ["path"] = disk }),
        ["folder"] = folder
    };

    private static IEnumerable<string?> Names(JsonNode? paths) => paths?.AsArray().Select(path => Path.GetFileName((string?)path)) ?? [];
}
