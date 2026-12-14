// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  <c>locations.json</c>: its data folders and libraries read back as written, a write that fails leaves the file as
///  it was, and what a later version wrote is kept.
/// </summary>
[TestClass]
public sealed class LocationsTests
{
    private string _folder = "";

    /// <summary>
    ///  Makes a folder for the test's file.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-locations-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (!OperatingSystem.IsWindows())
        {
            File.SetUnixFileMode(_folder, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute);
        }

        Directory.Delete(_folder, recursive: true);
    }

    /// <summary>
    ///  No file is no locations.
    /// </summary>
    [TestMethod]
    public void NoFileIsEmpty()
    {
        Locations locations = Locations.Load(Path.Join(_folder, "locations.json"));
        locations.DataFolders.Should().BeEmpty();
        locations.Libraries.Should().BeEmpty();
    }

    /// <summary>
    ///  Data folders and libraries read back as written, in order, with their flags, and a new folder is made for
    ///  the file.
    /// </summary>
    [TestMethod]
    public void RoundTrip()
    {
        string path = Path.Join(_folder, "Retrocore", "locations.json");
        Locations written = new();
        written.DataFolders.Add(new DataFolderLocation(@"C:\Users\pat\Documents\Retrocore", IsDefault: true));
        written.DataFolders.Add(new DataFolderLocation(@"\\nas\retro"));
        written.Libraries.Add(new LibraryLocation(@"D:\Mirrors\asimov", ReadOnly: true));
        written.Libraries.Add(new LibraryLocation(@"E:\Games"));
        written.Save(path);

        Locations read = Locations.Load(path);
        read.DataFolders.Select(folder => $"{folder.Path} {folder.IsDefault}").Should().Equal(
            @"C:\Users\pat\Documents\Retrocore True",
            @"\\nas\retro False");

        read.Libraries.Select(library => $"{library.Path} {library.ReadOnly}").Should().Equal(
            @"D:\Mirrors\asimov True",
            @"E:\Games False");

        JsonObject? file = JsonNode.Parse(File.ReadAllText(path))?.AsObject();
        (file?["dataFolders"]?[1]?.AsObject().ContainsKey("default")).Should().BeFalse("a false flag is left out");
        Directory.EnumerateFiles(Path.Join(_folder, "Retrocore")).Should().ContainSingle("no temporary file is left");
    }

    /// <summary>
    ///  Keys this version does not know, at the top and in entries, are written back as they were read.
    /// </summary>
    [TestMethod]
    public void KeepsWhatItDoesNotKnow()
    {
        string path = Path.Join(_folder, "locations.json");
        File.WriteAllText(path, """
            {
              "format": 2,
              "dataFolders": [ { "path": "/home/pat/Documents/Retrocore", "default": true, "color": "blue" } ],
              "libraries": [ { "path": "/mirrors/asimov", "readOnly": true, "index": "asimov.idx" } ],
              "romLibraries": [ { "path": "/roms" } ]
            }
            """);

        Locations locations = Locations.Load(path);
        locations.Libraries.Add(new LibraryLocation("/home/pat/Games"));
        locations.Save(path);

        JsonObject? file = JsonNode.Parse(File.ReadAllText(path))?.AsObject();
        (file?["format"]?.GetValue<int>()).Should().Be(2);
        (file?["romLibraries"]?[0]?["path"]?.GetValue<string>()).Should().Be("/roms");
        (file?["dataFolders"]?[0]?["color"]?.GetValue<string>()).Should().Be("blue");
        (file?["libraries"]?[0]?["index"]?.GetValue<string>()).Should().Be("asimov.idx");
        (file?["libraries"]?[1]?["path"]?.GetValue<string>()).Should().Be("/home/pat/Games");
    }

    /// <summary>
    ///  A write that fails leaves the file as it was, with no temporary file beside it: here the file is held open
    ///  on Windows, and its folder cannot be written elsewhere.
    /// </summary>
    [TestMethod]
    public void FailedWriteKeepsTheFile()
    {
        string path = Path.Join(_folder, "locations.json");
        Locations before = new();
        before.DataFolders.Add(new DataFolderLocation("/home/pat/Documents/Retrocore", IsDefault: true));
        before.Save(path);
        string kept = File.ReadAllText(path);

        Locations after = Locations.Load(path);
        after.DataFolders.Clear();
        after.Libraries.Add(new LibraryLocation("/mirrors/asimov"));

        if (OperatingSystem.IsWindows())
        {
            using (new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.None))
            {
                Action save = () => after.Save(path);
                save.Should().Throw<UnauthorizedAccessException>("the file is held open");
            }
        }
        else
        {
            File.SetUnixFileMode(_folder, UnixFileMode.UserRead | UnixFileMode.UserExecute);
            Action save = () => after.Save(path);
            save.Should().Throw<UnauthorizedAccessException>("the folder cannot be written");
            File.SetUnixFileMode(_folder, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute);
        }

        File.ReadAllText(path).Should().Be(kept);
        Directory.EnumerateFiles(_folder).Should().ContainSingle("no temporary file is left");
    }

    /// <summary>
    ///  A file that is not JSON, or not of the shape <c>locations.json</c> has, is reported rather than read as none.
    /// </summary>
    [TestMethod]
    public void BrokenFilesAreReported()
    {
        string path = Path.Join(_folder, "locations.json");
        foreach (string text in new[]
        {
            "not json",
            "[]",
            """{ "dataFolders": {} }""",
            """{ "dataFolders": [ 1 ] }""",
            """{ "libraries": [ { "readOnly": true } ] }""",
            """{ "dataFolders": [ { "path": "/a", "default": "yes" } ] }""",
            """{ "dataFolders": [], "dataFolders": [] }""",
            """{ "dataFolders": [ { "path": "/a", "path": "/b" } ] }""",
            """{ "romLibraries": [ { "path": "/a", "path": "/b" } ] }""",
        })
        {
            File.WriteAllText(path, text);
            Action load = () => Locations.Load(path);
            load.Should().Throw<InvalidDataException>("the file is {0}", text);
        }
    }
}
