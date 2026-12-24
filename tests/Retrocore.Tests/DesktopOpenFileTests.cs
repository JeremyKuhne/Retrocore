// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;
using System.Diagnostics;
using System.Text;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Open a Disk or Game: the machine a file is for, and the load command typed into it.
/// </summary>
[TestClass]
public sealed class DesktopOpenFileTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-open-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Every format a machine starts with is offered to that machine, and each choice made for a file is one of them.
    /// </summary>
    [TestMethod]
    public void EveryFormatHasMachines()
    {
        foreach (string format in MachineCatalog.Machines.SelectMany(MachineCatalog.StartChoices).SelectMany(choice => choice.Formats).Distinct())
        {
            string path = Write($"any.{format}", new byte[1024]);
            IReadOnlyList<StartFileChoice> choices = StartFile.Choices(path);
            choices.Should().NotBeEmpty(format);
            StartFile.Refusal(path).Should().BeNull(format);
            if (StartFile.Best(path) is { } best) { choices.Should().Contain(best, format); }
            else { choices.Count.Should().BeGreaterThan(1, format); }
        }
    }

    /// <summary>
    ///  A file goes to the machine its extension and size say.
    /// </summary>
    /// <param name="name">The file.</param>
    /// <param name="length">Its length.</param>
    /// <param name="machine">The machine, or null to ask.</param>
    [TestMethod]
    [DataRow("game.g64", 1000, "c64")]
    [DataRow("game.D64", 174_848, "c64")]
    [DataRow("game.t64", 1000, "c64")]
    [DataRow("game.d71", 349_696, "c128")]
    [DataRow("game.dsk", 143_360, "apple2-iie-enhanced")]
    [DataRow("game.po", 819_200, "apple2-iie-enhanced")]
    [DataRow("game.2mg", 819_264, "apple2-iie-enhanced")]
    [DataRow("game.hdv", 33_553_920, "apple2-iie-enhanced")]
    [DataRow("game.dsk", 337_568, "altair")]
    [DataRow("game.dsk", 256_256, "imsai")]
    [DataRow("game.vdk", 184_332, "dragon64")]
    [DataRow("game.atr", 92_176, "atari800xl")]
    [DataRow("game.ssd", 102_400, "bbcb")]
    [DataRow("game.atx", 100_208, "atari800xl")]
    [DataRow("game.ttp", 1024, "atarist")]
    [DataRow("game.rom", 8192, null)]
    [DataRow("game.st", 737_280, "atarist")]
    [DataRow("game.msa", 1024, "atarist")]
    [DataRow("game.stx", 1024, "atarist")]
    public void AFileGoesToItsMachine(string name, int length, string? machine)
    {
        string path = Write(name, new byte[length]);
        StartFile.Best(path)?.Machine.Id.Should().Be(machine);
        (StartFile.Best(path) is null).Should().Be(machine is null);
    }

    /// <summary>
    ///  A <c>.prg</c> goes by its first word: a GEMDOS program's to the Atari ST, and any other, the address it loads
    ///  at, to a Commodore.
    /// </summary>
    /// <param name="first">The first byte.</param>
    /// <param name="second">The second.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow(0x60, 0x1A, "atarist")]
    [DataRow(0x01, 0x08, "c64")]
    public void AProgramGoesByItsFirstWord(int first, int second, string machine)
    {
        byte[] file = new byte[0x20];
        file[0] = (byte)first;
        file[1] = (byte)second;
        string path = Write("game.prg", file);
        StartFileChoice best = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
        best.Machine.Id.Should().Be(machine);
        (StartFile.Configuration(best, path)["executable"] is not null).Should().Be(machine == "atarist");
    }

    /// <summary>
    ///  A Commodore disk goes to the machine whose BASIC its first program loads into.
    /// </summary>
    /// <param name="address">Where the program loads.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow(0x0801, "c64")]
    [DataRow(0xC000, "c64")]
    [DataRow(0x1201, "vic20")]
    [DataRow(0x1001, "vic20")]
    [DataRow(0x1C01, "c128")]
    [DataRow(0x0401, "pet4032")]
    public void ACommodoreDiskGoesByWhereItLoads(int address, string machine)
    {
        CbmDosDisk disk = CbmDosDisk.Format("GAME", "GA");
        disk.AddProgram("GAME", [(byte)address, (byte)(address >> 8), 0, 0]);
        string path = Write("where.d64", disk.ToD64());
        StartFileChoice best = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
        best.Machine.Id.Should().Be(machine);

        // $1201 is where a VIC-20's BASIC starts with 8 KB or more added.
        ((string?)StartFile.Configuration(best, path)["ramExpansion"]).Should().Be(address == 0x1201 ? "8k" : null);
    }

    /// <summary>
    ///  A disk image any maker's machine may have goes by its file system.
    /// </summary>
    /// <param name="kind">The kind of disk made.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("rsdos", "coco2")]
    [DataRow("cpm-altair", "altair")]
    [DataRow("cpm-8inch", "imsai")]
    [DataRow("dos33", "apple2-iie-enhanced")]
    public void ADiskGoesByItsFileSystem(string kind, string machine)
    {
        string path = Write($"{kind}.dsk", NewImage.Create(NewImage.Kinds.First(each => each.Id == kind), ".dsk"));
        (StartFile.Best(path)?.Machine.Id).Should().Be(machine);
    }

    /// <summary>
    ///  A Macintosh's 1.4 MB disk goes to the one whose drives take it, and an 800K one to the Plus.
    /// </summary>
    /// <param name="name">The image's name.</param>
    /// <param name="length">The disk's bytes.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("mac.img", 819_200, "macplus")]
    [DataRow("mac.dsk", 1_474_560, "macsefdhd")]
    [DataRow("mac.dc42", 819_200, "macplus")]
    [DataRow("mac.dc42", 1_474_560, "macsefdhd")]
    [DataRow("copy.img", 1_474_560, "macsefdhd")]
    public void AMacintoshDiskGoesToADriveThatTakesIt(string name, int length, string machine)
    {
        byte[] disk = new byte[length];
        byte[] volume = NewImage.Create(NewImage.Kinds.First(each => each.Id == "mac800"), ".img");
        volume.CopyTo(disk, 0);
        if (name.EndsWith(".dc42", StringComparison.Ordinal) || name == "copy.img")
        {
            MediaReading reading = MediaRecognizer.Read(disk, ".img")[0];
            disk = ImageConverter.Convert(disk, ".img", reading, "dc42").Image.Bytes;
        }

        (StartFile.Best(Write(name, disk))?.Machine.Id).Should().Be(machine);
    }

    /// <summary>
    ///  An archive says to extract it, and a file no machine takes says so.
    /// </summary>
    [TestMethod]
    public void OtherFilesAreRefusedInPlainWords()
    {
        StartFile.Refusal("game.zip").Should().Contain("Extract it");
        StartFile.Refusal("letter.docx").Should().Contain(".docx");
        StartFile.Refusal("game").Should().Contain("no extension");
    }

    /// <summary>
    ///  A ProDOS disk larger than a floppy opens in an Apple IIe, in the block drive its launch installs.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".2mg")]
    [DataRow(".hdv")]
    public void AProDosHardDiskOpensInAnAppleIIe(string extension)
    {
        NewImageKind kind = NewImage.Kinds.First(each => each.Id == "prodos");
        string path = Write($"hard{extension}", NewImage.Create(kind, extension));
        StartFileChoice best = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
        best.Machine.Id.Should().Be("apple2-iie-enhanced");
        using MachineHost host = new(StartFile.Configuration(best, path), saved: null);
        MachinePane.DrivesWith(host, path).Should().ContainSingle().Which.Kind.Should().Be(DeviceKind.BlockStorage);
    }

    /// <summary>
    ///  A Lisa's ProFile image that is not there is left to the launch, which makes it.
    /// </summary>
    [TestMethod]
    public void ANewProFileIsNotGone()
    {
        JsonObject lisa = new()
        {
            ["machine"] = "lisa",
            ["profile"] = Path.Join(s_root, "new.image"),
            ["profileSize"] = "5MB",
        };

        List<string> problems = [];
        MachineCatalog.WithoutGoneMedia(lisa, problems).Should().BeSameAs(lisa);
        problems.Should().BeEmpty();
    }

    /// <summary>
    ///  The command is typed once at READY., then RUN once the program has loaded.
    /// </summary>
    [TestMethod]
    public void LoadIsTypedThenRun()
    {
        LoadTyping typing = new("LOAD\"*\",8,1");
        typing.Next("  **** COMMODORE 64 BASIC V2 ****").Should().BeNull();
        typing.Next("  38911 BASIC BYTES FREE\n\nREADY.\n\n").Should().Be("LOAD\"*\",8,1\n");
        typing.Next("38911 BASIC BYTES FREE\nREADY.").Should().BeNull("it is not on the screen yet");
        typing.Next("READY.\nLOAD\"*\",8,1").Should().BeNull();
        typing.Next("READY.\nLOAD\"*\",8,1\n\nSEARCHING FOR *\nLOADING").Should().BeNull();
        typing.Next("READY.\nLOAD\"*\",8,1\n\nSEARCHING FOR *\nLOADING\nREADY.").Should().Be("RUN\n");
        typing.Done.Should().BeTrue();
        typing.Next("READY.").Should().BeNull();
    }

    /// <summary>
    ///  Nothing more is typed into a program that started itself, nor after an error.
    /// </summary>
    [TestMethod]
    public void RunIsNotTypedIntoAGameOrAfterAnError()
    {
        LoadTyping game = new("LOAD\"*\",8,1");
        game.Next("READY.").Should().NotBeNull();
        game.Next("READY.\nLOAD\"*\",8,1\nLOADING").Should().BeNull();
        game.Next("PRESS FIRE TO START").Should().BeNull();
        game.Done.Should().BeTrue();

        LoadTyping error = new("LOAD\"*\",8,1");
        error.Next("READY.").Should().NotBeNull();
        error.Next("READY.\nLOAD\"*\",8,1\n?FILE NOT FOUND  ERROR\nREADY.").Should().BeNull();
        error.Done.Should().BeTrue();
    }

    /// <summary>
    ///  A 64's disk opens, loads and runs by itself, from the file alone.
    /// </summary>
    [TestMethod]
    public void ADiskOpenedRunsItsProgram()
    {
        // 10 PRINT "HELLO FROM DISK"
        byte[] text = Encoding.ASCII.GetBytes("\"HELLO FROM DISK\"");
        int next = 0x0801 + 5 + text.Length + 1;
        CbmDosDisk disk = CbmDosDisk.Format("GAME", "GA");
        disk.AddProgram("GAME", [0x01, 0x08, (byte)next, (byte)(next >> 8), 10, 0, 0x99, .. text, 0, 0, 0]);
        string path = Write("hello.d64", disk.ToD64());

        StartFileChoice choice = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = new(user.Settings, user.Machines, named: StartFile.Configuration(choice, path));
        session.Host.SoundOn = false;
        session.Host.Speed = 0;
        session.Start();
        LoadTyping typing = new(StartFile.LoadCommand("c64", choice.Kind) ?? throw new AssertFailedException("No command."));
        Stopwatch watch = Stopwatch.StartNew();
        string screen = "";
        while (!screen.Contains("RUN\nHELLO FROM DISK", StringComparison.Ordinal) && watch.Elapsed < TimeSpan.FromSeconds(60))
        {
            screen = string.Join('\n', session.Host.ScreenText().Split('\n').Select(line => line.TrimEnd()));
            if (typing.Next(screen) is { } type) { session.Host.Type(type); }
            Thread.Sleep(20);
        }

        screen.Should().Contain("RUN\nHELLO FROM DISK");
        session.Stop();
    }

    /// <summary>
    ///  A machine built off reads game controllers once it starts, unless its configuration turns them off.
    /// </summary>
    /// <param name="id">The catalog machine.</param>
    /// <param name="row">Its hardware row for the ports.</param>
    [TestMethod]
    [DataRow("c64", "joysticks")]
    [DataRow("apple2-iie-enhanced", "gamePort")]
    [DataRow("atari800xl", "joysticks")]
    [DataRow("ti99-4a", "joysticks")]
    [DataRow("colecovision", "joysticks")]
    [DataRow("atarist", "joysticks")]
    public void AStartedMachineReadsControllers(string id, string row)
    {
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new AssertFailedException(id);
        foreach (bool read in (bool[])[true, false])
        {
            JsonObject configuration = MachineCatalog.Configuration(machine);
            if (!read) { configuration["controllers"] = false; }
            using MachineHost host = new(configuration, saved: null);
            host.SoundOn = false;
            if (read) { Text(host).Should().ContainEquivalentOf("read while it runs"); }
            host.Start();

            // A computer without SDL says why it cannot read them.
            Text(host).Contains("controllers off", StringComparison.OrdinalIgnoreCase).Should().Be(!read, Text(host));
            Text(host).Should().NotContainEquivalentOf("read while it runs");
        }

        string Text(MachineHost host) => host.Hardware().First(each => each.Id == row).Value;
    }

    /// <summary>
    ///  A disk opened while a machine that takes it is on show can go in each of its drives, or start a machine; one it
    ///  does not take can only start a machine.
    /// </summary>
    [TestMethod]
    public void AFileOpenedWithAMachineOnShowIsAskedAbout()
    {
        string apple = Write("disk.dsk", new byte[35 * 16 * 256]);
        string commodore = Write("disk.d64", new byte[174_848]);
        CatalogMachine machine = MachineCatalog.ById("apple2-iie-enhanced") ?? throw new AssertFailedException("No IIe.");
        using MachineHost host = new(MachineCatalog.Configuration(machine, StartKind.Disk, apple), saved: null);

        IReadOnlyList<QuickPickItem<OpenChoice>> items = MachinePane.OpenItems(host, StartFile.Best(apple), apple);
        QuickPickItem<OpenChoice>[] drives = [.. items.TakeWhile(item => item.Value?.Drive is not null)];
        drives.Should().HaveCount(2);
        drives[0].Description.Should().Be("replaces disk.dsk");
        drives[1].Description.Should().Be("empty");
        items.Skip(2).Select(item => item.Value).Should().Equal(
            new OpenChoice(Drive: null, StartFile.Best(apple)),
            new OpenChoice(Drive: null, Start: null));

        items = MachinePane.OpenItems(host, StartFile.Best(commodore), commodore);
        items.Where(item => item.Value?.Drive is not null).Should().BeEmpty();
        items[0].Label.Should().StartWith("Start Commodore 64");

        // A Macintosh's hard disk takes a format no machine starts with.
        CatalogMachine mac = MachineCatalog.ById("macplus") ?? throw new AssertFailedException("No Macintosh.");
        string hard = Write("hard.hda", new byte[512]);
        StartFile.Refusal(hard).Should().NotBeNull();
        MachinePane.OpenItems(host, best: null, hard).Should().BeEmpty();
        JsonObject withDisk = MachineCatalog.Configuration(mac);
        string roms = MacDebugTargetTests.RomFolder();
        try
        {
            withDisk["romDirectory"] = roms;
            withDisk["hardDisks"] = new JsonArray(hard);
            using MachineHost macHost = new(withDisk, saved: null);
            MachinePane.OpenItems(macHost, best: null, hard).Should().NotBeEmpty()
                .And.OnlyContain(item => item.Label.StartsWith("Insert in"));
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }

        string either = Write("either.rom", new byte[8192]);
        StartFile.Best(either).Should().BeNull();
        MachinePane.OpenItems(host, best: null, either).Should().BeEmpty("there is only a machine to choose");
    }

    /// <summary>
    ///  Ctrl with =, - and 0 zooms from the level it is at, in either window; a pane too narrow for its columns keeps
    ///  the names.
    /// </summary>
    [TestMethod]
    public void ZoomKeysAndNarrowPanes()
    {
        DesktopSettings settings = DesktopSettings.Load(path: null);
        settings.Zoom = 2;
        settings.ZoomFor(Key.OemPlus, KeyModifiers.Control).Should().Be(3);
        settings.ZoomFor(Key.Subtract, KeyModifiers.Control).Should().Be(1);
        settings.ZoomFor(Key.D0, KeyModifiers.Control).Should().Be(0);
        settings.ZoomFor(Key.D0, KeyModifiers.None).Should().BeNull();
        settings.ZoomFor(Key.D0, KeyModifiers.Control | KeyModifiers.Alt).Should().BeNull("a German keyboard's AltGr+0 types }");
        settings.ZoomFor(Key.S, KeyModifiers.Control).Should().BeNull();

        foreach (double width in (double[])[150, 234, 330, 450, 900])
        {
            double others = MediaPane.ColumnsFor(width).Split(',').Skip(1).Sum(column => double.Parse(column, CultureInfo.InvariantCulture));
            (width - others).Should().BeGreaterThanOrEqualTo(150);
        }
    }

    private static string Write(string name, byte[] bytes)
    {
        string folder = Path.Join(s_root, Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(folder);
        string path = Path.Join(folder, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }
}
