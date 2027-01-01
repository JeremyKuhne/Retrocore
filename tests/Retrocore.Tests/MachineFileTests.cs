// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  Machine files: they read back as written, keep what a later version wrote, open a newer format read-only, refuse
///  what is not a machine file, and launch as the extension's Start Machine launches a setup.
/// </summary>
[TestClass]
public sealed partial class MachineFileTests
{
    private static readonly string s_repository = RepositoryRoot();

    // As machine files are written: an apostrophe or an ampersand as it is.
    private static readonly JsonSerializerOptions s_relaxed = new()
    {
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    private string _folder = "";

    /// <summary>
    ///  Makes a folder for the test's files.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-machine-file-{Guid.NewGuid():N}");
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
    ///  A machine written and read back is the same machine, and the same text; writing it again unchanged writes
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void RoundTrip()
    {
        string path = Path.Join(_folder, "Work" + MachineFile.Extension);
        MachineFile machine = MachineFile.Create("Pat's Apple IIe & more", "apple2-iie-enhanced");
        machine.Description = "ProDOS with a Mockingboard";
        machine.Options = new JsonObject { ["sound"] = "mockingboard" };
        machine.Run = new MachineRun("disk", @"C:\Disks\ProDOS.po");
        machine.State = new JsonObject
        {
            ["cards"] = new JsonObject { ["4"] = "mockingboard", ["6"] = "diskII16" },
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject { ["path"] = @"C:\Disks\Work.po", ["lock"] = true },
                ["disk2"] = null,
            },
            ["settings"] = new JsonObject { ["slot4"] = new JsonObject { ["stereo"] = true } },
        };

        machine.Save(path).Should().BeTrue();
        DateTime written = File.GetLastWriteTimeUtc(path);

        MachineFile read = MachineFile.Read(path);
        read.Id.Should().Be(machine.Id);
        Guid.TryParse(read.Id, out _).Should().BeTrue("a new machine's id is a GUID");
        read.Name.Should().Be("Pat's Apple IIe & more");
        read.Description.Should().Be("ProDOS with a Mockingboard");
        read.Machine.Should().Be("apple2-iie-enhanced");
        read.Run.Should().Be(new MachineRun("disk", @"C:\Disks\ProDOS.po"));
        read.IsReadOnly.Should().BeFalse();
        JsonNode.DeepEquals(read.Options, machine.Options).Should().BeTrue();
        JsonNode.DeepEquals(read.State, machine.State).Should().BeTrue();
        read.ToText().Should().Be(File.ReadAllText(path));
        File.ReadAllText(path).Should().Contain(@"C:\\Disks\\Work.po").And.NotContain(@"\u");

        read.Save(path).Should().BeFalse("nothing changed");
        File.GetLastWriteTimeUtc(path).Should().Be(written);

        // Another system's line endings, or the keys in another order, are no change.
        string text = File.ReadAllText(path);
        string other = text.Contains("\r\n", StringComparison.Ordinal) ? text.Replace("\r\n", "\n", StringComparison.Ordinal) : text.Replace("\n", "\r\n", StringComparison.Ordinal);
        File.WriteAllText(path, other);
        read.Save(path).Should().BeFalse("only the line endings differ");
        File.ReadAllText(path).Should().Be(other);
        JsonObject reordered = [];
        foreach ((string key, JsonNode? value) in Object(text).Reverse()) { reordered[key] = value?.DeepClone(); }
        File.WriteAllText(path, reordered.ToJsonString(s_relaxed));
        read.Save(path).Should().BeFalse("only the order differs");

        // A file broken since it was read, or naming a key twice, is written again.
        File.WriteAllText(path, text.Replace("\"format\": 1,", "\"format\": 1, \"format\": 1,", StringComparison.Ordinal));
        read.Save(path).Should().BeTrue("a key named twice is no machine file");
        File.WriteAllText(path, "{");
        read.Save(path).Should().BeTrue("a broken file is no machine file");
        File.ReadAllText(path).Should().Be(text);

        read.State = new JsonObject { ["media"] = new JsonObject { ["disk1"] = null } };
        read.Save(path).Should().BeTrue();
        JsonNode.DeepEquals(MachineFile.Read(path).State, read.State).Should().BeTrue();
    }

    /// <summary>
    ///  The keys come out in the documented order, and what a machine leaves out is not written.
    /// </summary>
    [TestMethod]
    public void WritesOnlyWhatItHas()
    {
        MachineFile machine = MachineFile.Create("Bare", "c64", "desktop-1234");
        machine.Options = [];
        JsonObject written = Object(machine.ToText());
        written.Select(pair => pair.Key).Should().Equal("format", "id", "name", "machine");
        ((int?)written["format"]).Should().Be(MachineFile.CurrentFormat);
        ((string?)written["id"]).Should().Be("desktop-1234", "a machine moved from Retrocore Desktop keeps its recovery id");
    }

    /// <summary>
    ///  What a later version wrote, at the top or inside what this version reads, is kept when the file is written
    ///  again.
    /// </summary>
    [TestMethod]
    public void KeepsWhatItDoesNotKnow()
    {
        string path = Path.Join(_folder, "Later" + MachineFile.Extension);
        File.WriteAllText(path, """
            {
              "format": 1,
              "id": "abc",
              "name": "Later",
              "machine": "bbcb",
              "starred": true,
              "run": { "kind": "disk", "path": "Games/Elite.ssd", "shift": "held" },
              "media": { "disk0": { "library": "Software", "path": "Games/Elite.ssd", "sha256": "00" } }
            }
            """);

        MachineFile machine = MachineFile.Read(path);
        machine.Name = "Renamed";
        machine.Save(path).Should().BeTrue();

        JsonObject written = Object(File.ReadAllText(path));
        ((bool?)written["starred"]).Should().BeTrue();
        ((string?)written["name"]).Should().Be("Renamed");
        ((string?)written["media"]?["disk0"]?["library"]).Should().Be("Software");
        ((string?)written["media"]?["disk0"]?["sha256"]).Should().Be("00");
        ((string?)written["run"]?["shift"]).Should().Be("held");

        // The same kind of run from another file keeps nothing said of the old file.
        machine.Run = new MachineRun("disk", "Games/Revs.ssd");
        machine.Save(path).Should().BeTrue();
        Object(File.ReadAllText(path))["run"]?.AsObject().Select(pair => pair.Key).Should().Equal("kind", "path");

        // Nor does the old file, put back, bring back what was said of it.
        machine.Run = new MachineRun("disk", "Games/Elite.ssd");
        machine.Save(path).Should().BeTrue();
        Object(File.ReadAllText(path))["run"]?.AsObject().Select(pair => pair.Key).Should().Equal("kind", "path");

        // A file another host changed already, to what this one saves, is not written, and forgets the same.
        JsonObject shared = Object(File.ReadAllText(path));
        shared["run"] = new JsonObject { ["kind"] = "disk", ["path"] = "Games/Elite.ssd", ["shift"] = "held" };
        File.WriteAllText(path, shared.ToJsonString(s_relaxed));
        MachineFile other = MachineFile.Read(path);
        shared["run"] = new JsonObject { ["kind"] = "disk", ["path"] = "Games/Revs.ssd" };
        File.WriteAllText(path, shared.ToJsonString(s_relaxed));
        other.Run = new MachineRun("disk", "Games/Revs.ssd");
        other.Save(path).Should().BeFalse("the file already holds it");
        other.Run = new MachineRun("disk", "Games/Elite.ssd");
        other.Save(path).Should().BeTrue();
        Object(File.ReadAllText(path))["run"]?.AsObject().Select(pair => pair.Key).Should().Equal("kind", "path");

        // A run of another kind is the user's new choice, which keeps nothing of the old one.
        machine.Run = new MachineRun("tape", "Games/Elite.uef");
        machine.Save(path).Should().BeTrue();
        Object(File.ReadAllText(path))["run"]?.AsObject().Select(pair => pair.Key).Should().Equal("kind", "path");
    }

    /// <summary>
    ///  A save that fails leaves the file as it was, and forgets nothing of it: a run put back afterwards keeps what a
    ///  later version wrote in it.
    /// </summary>
    [TestMethod]
    public void FailedSaveChangesNothing()
    {
        string path = Path.Join(_folder, "Held" + MachineFile.Extension);
        const string Text = """
            { "format": 1, "id": "abc", "name": "Held", "machine": "bbcb",
              "run": { "kind": "disk", "path": "Games/Elite.ssd", "shift": "held" } }
            """;

        File.WriteAllText(path, Text);
        MachineFile machine = MachineFile.Read(path);
        machine.Run = new MachineRun("disk", "Games/Revs.ssd");

        if (OperatingSystem.IsWindows())
        {
            using (new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.None))
            {
                Action save = () => machine.Save(path);
                save.Should().Throw<IOException>("the file is held open");
            }
        }
        else
        {
            File.SetUnixFileMode(_folder, UnixFileMode.UserRead | UnixFileMode.UserExecute);
            Action save = () => machine.Save(path);
            save.Should().Throw<UnauthorizedAccessException>("the folder cannot be written");
            File.SetUnixFileMode(_folder, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute);
        }

        File.ReadAllText(path).Should().Be(Text);
        machine.Run = new MachineRun("disk", "Games/Elite.ssd");
        machine.Save(path);
        ((string?)Object(File.ReadAllText(path))["run"]?["shift"]).Should().Be("held");
    }

    /// <summary>
    ///  A file of a newer format is read, and refused for writing, leaving it as it was.
    /// </summary>
    [TestMethod]
    public void NewerFormatIsReadOnly()
    {
        string path = Path.Join(_folder, "Newer" + MachineFile.Extension);
        const string Text = """{ "format": 2, "id": "abc", "name": "Newer's", "machine": "c64", "grown": [1, 2], "run": { "kind": "snapshot" } }""";
        File.WriteAllText(path, Text);

        MachineFile machine = MachineFile.Read(path);
        machine.IsReadOnly.Should().BeTrue();
        machine.Format.Should().Be(2);
        machine.Name.Should().Be("Newer's");
        machine.Run.Should().Be(new MachineRun("snapshot", Path: null), "a newer version's run is read");
        Action launch = () => machine.Launch(Folders(), workspaceFolder: null);
        launch.Should().Throw<InvalidDataException>().WithMessage("*kind 'snapshot'*");

        Action save = () => machine.Save(path);
        save.Should().Throw<InvalidOperationException>().WithMessage("*newer format (2)*");
        File.ReadAllText(path).Should().Be(Text);
    }

    /// <summary>
    ///  What is not a machine file this version can read is refused as broken, naming the file.
    /// </summary>
    /// <param name="text">The file's text.</param>
    /// <param name="message">What the refusal says.</param>
    [TestMethod]
    [DataRow("not json", "*not JSON*")]
    [DataRow("[]", "*JSON object*")]
    [DataRow("""{ "id": "a", "name": "n", "machine": "c64" }""", "*format*")]
    [DataRow("""{ "format": 0, "id": "a", "name": "n", "machine": "c64" }""", "*format*")]
    [DataRow("""{ "format": 1, "name": "n", "machine": "c64" }""", "*no id*")]
    [DataRow("""{ "format": 1, "id": "a/b", "name": "n", "machine": "c64" }""", "*letters, digits*")]
    [DataRow("""{ "format": 1, "id": "a", "machine": "c64" }""", "*no name*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "", "machine": "c64" }""", "*no name*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "  ", "machine": "c64" }""", "*no name*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n" }""", "*no machine*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n", "machine": "c64", "options": [] }""", "*options must be an object*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n", "machine": "c64", "run": { "kind": "game", "path": "x" } }""", "*kind 'game'*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n", "machine": "c64", "run": { "kind": "tape" } }""", "*no path*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n", "machine": "c64", "run": { "kind": "dosSource", "path": "x", "dos": "3.3" } }""", "*dos*")]
    [DataRow("""{ "format": 1, "id": "a", "name": "n", "machine": "c64", "media": { "disk8": null, "disk8": null } }""", "*not JSON*")]
    public void BrokenFilesAreRefused(string text, string message)
    {
        string path = Path.Join(_folder, "Broken" + MachineFile.Extension);
        File.WriteAllText(path, text);
        Action read = () => MachineFile.Read(path);
        read.Should().Throw<InvalidDataException>().WithMessage(message).WithMessage($"*{Path.GetFileName(path)}*");
    }

    /// <summary>
    ///  A machine's name cannot be changed to one a machine file cannot have.
    /// </summary>
    [TestMethod]
    public void NameCannotBeBlank()
    {
        MachineFile machine = MachineFile.Create("Pat's", "c64");
        Action blank = () => machine.Name = "  ";
        blank.Should().Throw<ArgumentException>();
        machine.Name.Should().Be("Pat's");
    }

    /// <summary>
    ///  A new machine needs a name, a machine in the catalog and an id a journal takes.
    /// </summary>
    [TestMethod]
    public void CreateRefusesWhatCannotBe()
    {
        Action noName = () => MachineFile.Create(" ", "c64");
        noName.Should().Throw<ArgumentException>();
        Action noMachine = () => MachineFile.Create("Pat's", "holodeck");
        noMachine.Should().Throw<ArgumentException>().WithMessage("*holodeck*");
        Action badId = () => MachineFile.Create("Pat's", "c64", new string('a', 65));
        badId.Should().Throw<ArgumentException>().WithMessage("*at most 64*");
    }

    /// <summary>
    ///  A machine launches as the extension's Start Machine launches a setup of it (<c>startFlow.ts</c>'s
    ///  <c>setupConfiguration</c>): the catalog machine's launch options, its options over them, then what it runs;
    ///  with its name, its id as the recovery id, and its cards and media as the saved machine.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="run">The run, as the file has it, or null.</param>
    /// <param name="expected">The launch options besides the name, the recovery id and the saved machine.</param>
    [TestMethod]
    [DataRow("apple2-iie-enhanced", null, """{ "machine": "apple2", "model": "iie-enhanced", "stopOnEntry": false }""")]
    [DataRow("trs80-model1-level1", null, """{ "machine": "trs80-model1", "rom": "level1", "stopOnEntry": false }""")]
    [DataRow("apple2-iiplus", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "apple2", "model": "iiplus", "stopOnEntry": false, "diskImage": "a.dsk" }""")]
    [DataRow("kaypro2", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "kaypro2", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("bbcb", """{ "kind": "disk", "path": "a.ssd" }""", """{ "machine": "bbc", "model": "bbcb", "stopOnEntry": false, "disks": ["a.ssd"], "boot": true }""")]
    [DataRow("trs80-model100", """{ "kind": "disk", "path": "a.pdd1" }""", """{ "machine": "trs80-model100", "model": "100", "stopOnEntry": false, "tpdd": "a.pdd1" }""")]
    [DataRow("tandy102", """{ "kind": "disk", "path": "a.pdd2" }""", """{ "machine": "trs80-model100", "model": "102", "stopOnEntry": false, "tpdd": "a.pdd2" }""")]
    [DataRow("pet4032", """{ "kind": "tape", "path": "a.tap" }""", """{ "machine": "pet", "model": "pet4032", "stopOnEntry": false, "cassette1": "a.tap" }""")]
    [DataRow("pet4032", """{ "kind": "disk", "path": "a.d67" }""", """{ "machine": "pet", "model": "pet4032", "stopOnEntry": false, "disks": ["a.d67"] }""")]
    [DataRow("coco2", """{ "kind": "tape", "path": "a.cas" }""", """{ "machine": "coco", "model": "coco2", "stopOnEntry": false, "cassette": "a.cas" }""")]
    [DataRow("coco2", """{ "kind": "cartridge", "path": "a.ccc" }""", """{ "machine": "coco", "model": "coco2", "stopOnEntry": false, "cartridge": "a.ccc" }""")]
    [DataRow("atari800", """{ "kind": "cartridge", "path": "a.rom" }""", """{ "machine": "atari800", "model": "atari800", "stopOnEntry": false, "cartridge": "a.rom", "basicCartridge": "none" }""")]
    [DataRow("atari400", """{ "kind": "cartridge", "path": "a.rom" }""", """{ "machine": "atari800", "model": "atari400", "stopOnEntry": false, "cartridge": "a.rom", "basicCartridge": "none" }""")]
    [DataRow("vic20", """{ "kind": "cartridge", "path": "a.b0" }""", """{ "machine": "vic20", "stopOnEntry": false, "cartridge": "a.b0" }""")]
    [DataRow("c64", """{ "kind": "cartridge", "path": "a.crt" }""", """{ "machine": "c64", "stopOnEntry": false, "cartridge": "a.crt" }""")]
    [DataRow("colecovision", """{ "kind": "cartridge", "path": "a.col" }""", """{ "machine": "colecovision", "stopOnEntry": false, "cartridge": "a.col" }""")]
    [DataRow("msx", """{ "kind": "cartridge", "path": "a.rom" }""", """{ "machine": "msx", "stopOnEntry": false, "cartridge": "a.rom" }""")]
    [DataRow("msx", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "msx", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("cx5m", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "msx", "model": "cx5m", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("nms8250", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "msx", "model": "nms8250", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("fsa1wx", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "msx", "model": "fsa1wx", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("fsa1st", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "msx", "model": "fsa1st", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("ibmpc", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "ibmpc", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("ibmpcxt", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "ibmpc", "model": "5160", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("ibmpcat", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "ibmpc", "model": "5170", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("clone286", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "ibmpc", "model": "clone286", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("pcjr", """{ "kind": "cartridge", "path": "a.rom" }""", """{ "machine": "pcjr", "stopOnEntry": false, "cartridge": "a.rom" }""")]
    [DataRow("tandy1000sx", """{ "kind": "disk", "path": "a.img" }""", """{ "machine": "tandy1000", "model": "1000sx", "stopOnEntry": false, "disks": ["a.img"] }""")]
    [DataRow("msx", """{ "kind": "tape", "path": "a.cas" }""", """{ "machine": "msx", "stopOnEntry": false, "cassette": "a.cas" }""")]
    [DataRow("spectrum", """{ "kind": "tape", "path": "a.tzx" }""", """{ "machine": "spectrum", "stopOnEntry": false, "cassette": "a.tzx" }""")]
    [DataRow("spectrum16", """{ "kind": "executable", "path": "a.sna" }""", """{ "machine": "spectrum", "model": "16k", "stopOnEntry": false, "executable": "a.sna" }""")]
    [DataRow("zx80", """{ "kind": "executable", "path": "a.o" }""", """{ "machine": "zx81", "model": "zx80", "stopOnEntry": false, "executable": "a.o" }""")]
    [DataRow("ts1500", """{ "kind": "tape", "path": "a.p" }""", """{ "machine": "zx81", "model": "ts1500", "stopOnEntry": false, "cassette": "a.p" }""")]
    [DataRow("jupiterace", """{ "kind": "tape", "path": "a.tap" }""", """{ "machine": "jupiterace", "stopOnEntry": false, "cassette": "a.tap" }""")]
    [DataRow("jupiterace", """{ "kind": "executable", "path": "a.ace" }""", """{ "machine": "jupiterace", "stopOnEntry": false, "executable": "a.ace" }""")]
    [DataRow("jupiterace", """{ "kind": "forth", "path": "a.fth" }""", """{ "machine": "jupiterace", "stopOnEntry": false, "forth": "a.fth" }""")]
    [DataRow("cpc464", """{ "kind": "tape", "path": "a.cdt" }""", """{ "machine": "cpc", "model": "464", "stopOnEntry": false, "cassette": "a.cdt" }""")]
    [DataRow("cpc6128", """{ "kind": "disk", "path": "a.dsk" }""", """{ "machine": "cpc", "stopOnEntry": false, "disks": ["a.dsk"] }""")]
    [DataRow("adam", """{ "kind": "cartridge", "path": "a.col" }""", """{ "machine": "adam", "stopOnEntry": false, "cartridge": "a.col" }""")]
    [DataRow("atari400", """{ "kind": "executable", "path": "a.xex" }""", """{ "machine": "atari800", "model": "atari400", "stopOnEntry": false, "executable": "a.xex" }""")]
    [DataRow("atari1200xl", """{ "kind": "cartridge", "path": "a.rom" }""", """{ "machine": "atari800", "model": "atari1200xl", "stopOnEntry": false, "cartridge": "a.rom", "basicCartridge": "none" }""")]
    [DataRow("atari800xl", """{ "kind": "executable", "path": "a.xex" }""", """{ "machine": "atari800", "model": "atari800xl", "stopOnEntry": false, "executable": "a.xex" }""")]
    [DataRow("apple1", """{ "kind": "source", "path": "a.asm" }""", """{ "machine": "apple1", "stopOnEntry": true, "source": "a.asm" }""")]
    [DataRow("altair", """{ "kind": "program", "path": "a.com" }""", """{ "machine": "altair", "stopOnEntry": true, "program": "a.com" }""")]
    [DataRow("altair", """{ "kind": "basic", "path": "a.bas", "basicDisk": "basic.dsk" }""", """{ "machine": "altair", "stopOnEntry": true, "basic": "a.bas", "disks": ["basic.dsk"] }""")]
    [DataRow("adam", """{ "kind": "basic", "path": "a.smartbasic.bas", "basicTape": "smartbas.ddp" }""", """{ "machine": "adam", "stopOnEntry": true, "basic": "a.smartbasic.bas", "dataPack1": "smartbas.ddp" }""")]
    [DataRow("ti99-4a", """{ "kind": "basic", "path": "a.tixb.bas", "basicModule": "xb.rpk" }""", """{ "machine": "ti99-4a", "stopOnEntry": true, "basic": "a.tixb.bas", "cartridge": "xb.rpk" }""")]
    [DataRow("apple2-iie", """{ "kind": "dosSource", "path": "a.s" }""", """{ "machine": "apple2", "model": "iie", "stopOnEntry": false, "source": "a.s", "dos": "3.3" }""")]
    [DataRow("apple2-iie", """{ "kind": "dosSource", "path": "a.s", "dos": "3.2" }""", """{ "machine": "apple2", "model": "iie", "stopOnEntry": false, "source": "a.s", "dos": "3.2" }""")]
    public void LaunchesAsStartMachineDoes(string machine, string? run, string expected)
    {
        MachineFile file = MachineFile.Create("Pat's", machine, "pats-machine");
        if (run is not null) { file.Run = MachineRun.Read(Object(run)); }
        JsonObject launch = file.Launch(Folders(), workspaceFolder: null);

        ((string?)launch["name"]).Should().Be("Pat's");
        ((string?)launch["recoveryId"]).Should().Be("pats-machine");
        launch.Remove("name");
        launch.Remove("recoveryId");
        launch.ContainsKey("machineState").Should().BeFalse("the file records no cards or media");
        JsonNode.DeepEquals(launch, JsonNode.Parse(expected)).Should().BeTrue(launch.ToJsonString());
    }

    /// <summary>
    ///  The machine's options go over its catalog machine's launch options, its run over both, and its cards, settings
    ///  and media are the saved machine a launch restores.
    /// </summary>
    [TestMethod]
    public void OptionsAndStateGoInTheLaunch()
    {
        MachineFile file = MachineFile.Create("Model I", "trs80-model1-level1");
        file.Options = new JsonObject
        {
            ["rom"] = "level2",
            ["revision"] = "1.2",
            ["ramKilobytes"] = 16,
            ["cassette"] = "options.cas",
        };

        file.Run = new MachineRun("tape", "game.cas");
        file.State = new JsonObject
        {
            ["media"] = new JsonObject { ["cassette"] = new JsonObject { ["path"] = "other.cas" } },
        };

        JsonObject launch = file.Launch(Folders(), workspaceFolder: null);
        ((string?)launch["rom"]).Should().Be("level2", "the options go over the catalog machine's level1");
        ((string?)launch["revision"]).Should().Be("1.2");
        ((int?)launch["ramKilobytes"]).Should().Be(16);
        ((string?)launch["cassette"]).Should().Be("game.cas", "the run goes over the options");
        JsonNode.DeepEquals(launch["machineState"], file.State).Should().BeTrue();

        // The launch is a copy: changing it changes nothing in the machine.
        JsonObject launched = launch["machineState"]?["media"] as JsonObject ?? throw new AssertFailedException("No media.");
        launched["cassette"] = null;
        ((string?)file.State["media"]?["cassette"]?["path"]).Should().Be("other.cas");
    }

    /// <summary>
    ///  The variables a machine file's paths hold are put in, as VS Code puts them in a launch; one only a launch from
    ///  VS Code knows is left as it is.
    /// </summary>
    [TestMethod]
    public void VariablesArePutIn()
    {
        string workspace = Path.Join(_folder, "retro-games");
        MachineFile file = MachineFile.Create("Vars", "apple2-iie");
        file.Run = new MachineRun("disk", "${workspaceFolder}/disks/${workspaceFolderBasename}.dsk");
        file.State = new JsonObject
        {
            ["media"] = new JsonObject
            {
                ["disk2"] = new JsonObject { ["path"] = "${userHome}/Disks/${env:RETRO_DISK}" },
                ["disk1"] = new JsonObject { ["path"] = "${file}" },
            },
        };

        JsonObject launch = file.Launch(Folders(new() { ["RETRO_DISK"] = "work.po" }), workspace);
        ((string?)launch["diskImage"]).Should().Be($"{workspace}/disks/retro-games.dsk");
        ((string?)launch["machineState"]?["media"]?["disk2"]?["path"]).Should().Be("/home/pat/Disks/work.po");
        ((string?)launch["machineState"]?["media"]?["disk1"]?["path"]).Should().Be("${file}");

        // Without a workspace, and with a variable that is not set.
        JsonObject alone = file.Launch(Folders(), workspaceFolder: null);
        ((string?)alone["diskImage"]).Should().Be("${workspaceFolder}/disks/${workspaceFolderBasename}.dsk");
        ((string?)alone["machineState"]?["media"]?["disk2"]?["path"]).Should().Be("/home/pat/Disks/");

        // The file itself keeps the variables.
        ((string?)file.State["media"]?["disk2"]?["path"]).Should().Be("${userHome}/Disks/${env:RETRO_DISK}");
    }

    /// <summary>
    ///  A machine the catalog does not have, as a newer version's, is read but cannot be launched.
    /// </summary>
    [TestMethod]
    public void UnknownMachineDoesNotLaunch()
    {
        MachineFile file = MachineFile.Parse("""{ "format": 1, "id": "a", "name": "Future", "machine": "holodeck" }""");
        file.Machine.Should().Be("holodeck");
        Action launch = () => file.Launch(Folders(), workspaceFolder: null);
        launch.Should().Throw<InvalidDataException>().WithMessage("*holodeck*newer version*");
    }

    /// <summary>
    ///  Each catalog machine's disk and tape go in the launch options the extension's catalog names for it, and the
    ///  runs are made as <c>startFlow.ts</c>'s <c>setupConfiguration</c> makes them, which these lines of it show.
    /// </summary>
    [TestMethod]
    public void RunsMatchTheExtensions()
    {
        string machines = File.ReadAllText(Path.Join(s_repository, "extension", "src", "machines.ts"));
        int checkedMachines = 0;
        foreach (Match entry in CatalogEntry().Matches(machines))
        {
            string id = entry.Groups["id"].Value;
            Match tapeOption = TapeOption().Match(entry.Groups["body"].Value);
            Match diskOption = DiskOption().Match(entry.Groups["body"].Value);
            CatalogMachine machine = CatalogMachine.Find(id) ?? throw new AssertFailedException($"The hosts' catalog has no {id}.");
            machine.TapeOption.Should().Be(tapeOption.Success ? tapeOption.Groups["option"].Value : "cassette", id);
            machine.DiskOption.Should().Be(diskOption.Success ? diskOption.Groups["option"].Value : "disks", id);
            checkedMachines++;
        }

        checkedMachines.Should().Be(CatalogMachine.All.Count);

        string startFlow = File.ReadAllText(Path.Join(s_repository, "extension", "src", "startFlow.ts"));
        startFlow.Should().Contain("{ ...launchConfiguration(machine, setupName(machine, setup)), ...setup.options }");
        startFlow.Should().Contain("Object.assign(configuration, { source: path, stopOnEntry: true });");
        startFlow.Should().Contain("Object.assign(configuration, { program: path, stopOnEntry: true });");
        startFlow.Should().Contain("Object.assign(configuration, { basic: path, stopOnEntry: true });");
        startFlow.Should().Contain("if (setup.basicDisk !== undefined) configuration.disks = [setup.basicDisk];");
        startFlow.Should().Contain("""if (setup.basicTape !== undefined) configuration[machine.tapeOption ?? "cassette"] = setup.basicTape;""");
        startFlow.Should().Contain("if (setup.basicModule !== undefined) configuration.cartridge = setup.basicModule;");
        startFlow.Should().Contain("configuration.forth = path;");
        startFlow.Should().Contain("""const diskOption = machine.diskOption ?? "disks";""");
        startFlow.Should().Contain(
            """configuration[diskOption] = diskOption === "disks" || diskOption === "microdrives" ? [path] : path;""");

        startFlow.Should().Contain("""if (machine.configuration.machine === "bbc") configuration.boot = true;""");
        startFlow.Should().Contain("""configuration[machine.tapeOption ?? "cassette"] = path;""");
        startFlow.Should().Contain("Object.assign(configuration, { executable: path });");
        startFlow.Should().Contain("machine.configuration.machine === \"atari800\"");
        startFlow.Should().Contain("{ cartridge: path, basicCartridge: \"none\" }");
        startFlow.Should().Contain(": { cartridge: path });");
        startFlow.Should().Contain("""Object.assign(configuration, { source: path, dos: setup.dos ?? "3.3", stopOnEntry: false });""");
        File.ReadAllText(Path.Join(s_repository, "extension", "src", "machines.ts"))
            .Should().Contain("{ type: \"retrocore\", request: \"launch\", name, ...machine.configuration, stopOnEntry: false }");
    }

    // A JSON object's text, read.
    private static JsonObject Object(string text) =>
        JsonNode.Parse(text) as JsonObject ?? throw new AssertFailedException($"Not a JSON object: {text}");

    // A Linux user's folders, with the variables given.
    private static PlaceFolders Folders(Dictionary<string, string>? variables = null) => new(
        "/home/pat/.config",
        "/home/pat/.local/share",
        "/home/pat/Documents",
        "/home/pat",
        name => variables?.GetValueOrDefault(name),
        _ => true);

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }

    [GeneratedRegex("""\bid: "(?<id>[^"]+)",(?<body>.*?)\bchoices:""", RegexOptions.Singleline)]
    private static partial Regex CatalogEntry();

    [GeneratedRegex("\\btapeOption: \"(?<option>[^\"]+)\"")]
    private static partial Regex TapeOption();

    [GeneratedRegex("\\bdiskOption: \"(?<option>[^\"]+)\"")]
    private static partial Regex DiskOption();
}
