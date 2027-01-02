// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Opening a file on its own: the machine a file is for, and the load command typed into it.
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
    [DataRow("game.nbz", 1000, "c64")]
    [DataRow("game.nib", 1000, "c64")]
    [DataRow("game.nib", 232960, "apple2-iie-enhanced")]
    [DataRow("game.D64", 174_848, "c64")]
    [DataRow("game.t64", 1000, "c64")]
    [DataRow("game.d71", 349_696, "c128")]
    [DataRow("game.d81", 819_200, "c64")]
    [DataRow("game.dsk", 143_360, "apple2-iie-enhanced")]
    [DataRow("game.po", 819_200, "apple2-iie-enhanced")]
    [DataRow("game.2mg", 819_264, "apple2-iie-enhanced")]
    [DataRow("game.hdv", 33_553_920, "apple2-iie-enhanced")]
    [DataRow("game.dsk", 337_568, "altair")]
    [DataRow("game.dsk", 256_256, "imsai")]
    [DataRow("game.vdk", 184_332, "dragon64")]
    [DataRow("dos.nsi", 89_600, "altair")]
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
    ///  A machine named for a file starts with it whatever its contents say, or not at all when it takes no such file.
    /// </summary>
    /// <param name="name">The file.</param>
    /// <param name="length">Its length.</param>
    /// <param name="model">The machine named.</param>
    /// <param name="kind">What the file is to it, or null when it takes no such file.</param>
    [TestMethod]
    [DataRow("model.dsk", 143_360, "apple2-iic", "Disk")]
    [DataRow("model.d64", 174_848, "c128", "Disk")]
    [DataRow("model.rom", 8192, "msx", "Cartridge")]
    [DataRow("model.atr", 92_176, "atari800", "Disk")]
    [DataRow("model.d64", 174_848, "macplus", null)]
    public void ANamedMachineTakesTheFile(string name, int length, string model, string? kind)
    {
        string path = Write(name, new byte[length]);
        StartFileChoice? choice = StartFile.On(path, Machine(model));
        (choice?.Kind.ToString()).Should().Be(kind);
        choice?.Machine.Id.Should().Be(model);
    }

    /// <summary>
    ///  A program is a tape's before it is a cartridge's on a machine named for it too.
    /// </summary>
    [TestMethod]
    public void AProgramOnANamedMachineIsNotACartridge() =>
        (StartFile.On(Write("model.prg", [0x01, 0x10, 0, 0]), Machine("vic20"))?.Kind.ToString()).Should().Be("Tape");

    /// <summary>
    ///  A <c>.tap</c> tape in MITS's loaders' format goes to the Altair, with the terminal on the board its software
    ///  uses; one that BASIC saved starts nothing, so it is asked about, and any other is a Commodore's.
    /// </summary>
    [TestMethod]
    public void AnAltairTapeGoesToTheAltair()
    {
        foreach ((byte leader, string? console) in new (byte, string?)[] { (0xC2, null), (0xAE, "sio") })
        {
            byte[] tape = [.. Enumerable.Repeat(leader, 40), 0x3C, 0x01, 0x00, 0x01, 0x76, 0x77, 0x78, 0x00, 0x01];
            string path = Write("mits.tap", tape);
            StartFileChoice best = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
            best.Should().Be(new StartFileChoice(Machine("altair"), StartKind.Tape));
            JsonObject configuration = StartFile.Configuration(best, path);
            ((string?)configuration["cassette"]).Should().Be(path);
            ((bool?)configuration["upperCase"]).Should().BeTrue();
            ((string?)configuration["console"] ?? "2sio").Should().Be(console ?? "2sio");
        }

        byte[] saved = [0xD3, 0xD3, 0xD3, (byte)'P', 0x07, 0x19, 0x0A, 0x00, 0x80, 0x00, 0x00, 0x00];
        StartFile.Best(Write("basic.tap", saved)).Should().BeNull();
        StartFile.Best(Write("game.tap", [.. "C64-TAPE-RAW"u8, .. new byte[100]]))?.Machine.Id.Should().Be("c64");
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
    ///  A 1581's disk goes to the 128 for its BASIC's programs, and otherwise to the 64, as no other machine takes one.
    /// </summary>
    /// <param name="address">Where its program loads.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow(0x0801, "c64")]
    [DataRow(0x1001, "c64")]
    [DataRow(0x0401, "c64")]
    [DataRow(0x1C01, "c128")]
    public void ADiskOfA1581GoesToAMachineThatTakesIt(int address, string machine)
    {
        byte[] image = NewImage.Create(NewImage.Kinds.First(each => each.Id == "commodore-1581"), ".d81");
        IEditableVolume volume = (IEditableVolume)MediaRecognizer.Read(image, "d81")[0].Volumes[0];
        byte[] program = [(byte)address, (byte)(address >> 8), 0, 0];
        StartFile.Best(Write("where.d81", volume.Write("GAME", program)))?.Machine.Id.Should().Be(machine);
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
    ///  An Altair's Minidisk goes to the Altair, which it gives the 88-MDS and keeps to it, as an 8-inch disk does the
    ///  88-DCDD.
    /// </summary>
    [TestMethod]
    public void AnAltairsDiskKeepsItsController()
    {
        string path = Write("mini.dsk", NewImage.Create(NewImage.Kinds.First(each => each.Id == "cpm-altair-minidisk"), ".dsk"));
        CatalogMachine altair = Machine("altair");
        StartFile.Best(path).Should().Be(new StartFileChoice(altair, StartKind.Disk));
        StartFile.Best(Write("used.dsk", new byte[76_720]))?.Machine.Id.Should().Be("altair", "the size says so");

        MachineChoice controller = altair.Choices.Single(choice => choice.Option == "diskController");
        JsonObject mini = MachineCatalog.Configuration(altair, StartKind.Disk, path);
        MachineCatalog.Value(controller, mini).Should().Be("minidisk");
        MachineCatalog.Refusal("Altair", mini, controller, "minidisk").Should().BeNull();
        MachineCatalog.Refusal("Altair", mini, controller, value: true)
            .Should().Be("Altair starts with a Minidisk, so it keeps the 88-MDS.");

        // An empty drive takes either controller.
        JsonObject empty = MachineCatalog.Configuration(altair);
        empty["disks"] = new JsonArray((JsonNode?)null);
        MachineCatalog.Refusal("Altair", empty, controller, "minidisk").Should().BeNull();

        // A first disk that is gone leaves the next to say.
        JsonObject gone = MachineCatalog.Configuration(altair);
        gone["disks"] = new JsonArray(path + ".gone", path);
        MachineCatalog.WithoutGoneMedia(gone, [])["diskController"]?.GetValue<string>().Should().Be("minidisk");

        JsonObject large = MachineCatalog.Configuration(altair, StartKind.Disk, Write("large.dsk", new byte[337_568]));
        MachineCatalog.Value(controller, large).Should().Be(expected: true);
        MachineCatalog.Refusal("Altair", large, controller, "minidisk")
            .Should().Be("Altair starts with an 8-inch disk, so it keeps the 88-DCDD.");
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
        StartFile.Refusal("game.7z").Should().Contain("Extract it");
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
        StartupRun typing = new(Script("c64", StartKind.Disk, "game.d64"));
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
        StartupRun game = new(Script("c64", StartKind.Disk, "game.d64"));
        game.Next("READY.").Should().NotBeNull();
        game.Next("READY.\nLOAD\"*\",8,1\nLOADING").Should().BeNull();
        game.Next("PRESS FIRE TO START").Should().BeNull();
        game.Done.Should().BeTrue();

        StartupRun error = new(Script("c64", StartKind.Disk, "game.d64"));
        error.Next("READY.").Should().NotBeNull();
        error.Next("READY.\nLOAD\"*\",8,1\n?FILE NOT FOUND  ERROR\nREADY.").Should().BeNull();
        error.Done.Should().BeTrue();

        // Atari BASIC's has its number after it, 143 for a checksum, and no READY until the next command.
        string tape = Path.Join(Path.GetTempPath(), $"retrocore-error-{Guid.NewGuid():N}.cas");
        File.WriteAllBytes(tape, new AtariTape(AtariTapeBuilder.File(new byte[20])).ToCas());
        try
        {
            error = new(Script("atari800xl", StartKind.Tape, tape));
            error.Next("READY").Should().Be("CLOAD\n");
            error.Next("READY\nCLOAD").Should().Be("\n");
            error.Next("READY\nCLOAD\n\nERROR-   143").Should().BeNull();
            error.Done.Should().BeTrue();
        }
        finally
        {
            File.Delete(tape);
        }
    }

    /// <summary>
    ///  A Color Computer's tape clears the screen as it loads, so only its prompt tells when to run it.
    /// </summary>
    [TestMethod]
    public void AColorTapeIsLoadedByItsType()
    {
        string path = Write("code.cas", ColorTape(type: 2, [0x20, 0xFE]));
        StartupRun typing = new(Script("coco2", StartKind.Tape, path));
        typing.Next("EXTENDED COLOR BASIC 1.1\nOK").Should().Be("CLOADM\n");
        typing.Next("EXTENDED COLOR BASIC 1.1\nOK").Should().BeNull("it is not on the screen yet");
        typing.Next("OK\nCLOADM").Should().BeNull();
        typing.Next("F CODE").Should().BeNull();
        typing.Next("F CODE\nOK").Should().Be("EXEC\n");
        typing.Done.Should().BeTrue();

        Script("dragon64", StartKind.Tape, Write("basic.cas", ColorTape(type: 0, [0, 0]))).Command.Should().Be("CLOAD");
        LoadScript.For(Machine("coco2"), StartKind.Tape, Write("text.cas", ColorTape(type: 1, [0x41]))).Should().BeNull();
    }

    /// <summary>
    ///  A TRS-80's questions are answered before its tape is loaded, with the speed the tape was recorded at.
    /// </summary>
    /// <param name="fast">Whether it is a 1500 baud tape.</param>
    /// <param name="speed">The answer.</param>
    [TestMethod]
    [DataRow(false, "L")]
    [DataRow(true, "H")]
    public void ATrs80TapeAnswersTheQuestionsFirst(bool fast, string speed)
    {
        byte[] program = [0xD3, 0xD3, 0xD3, (byte)'H', 0xF2, 0x42, 10, 0, 0x80, 0, 0, 0];
        byte[] leader = [.. Enumerable.Repeat((byte)(fast ? 0x55 : 0), 64), (byte)(fast ? 0x7F : 0xA5)];
        StartupRun typing = new(Script("trs80-model3", StartKind.Tape, Write("h.cas", [.. leader, .. program])));
        typing.Next("Cass?").Should().Be(speed);
        typing.Next($"Cass? {speed}").Should().BeNull();
        typing.Next($"Cass? {speed}\nMemory Size? _").Should().Be("\n");
        typing.Next("Memory Size?\nREADY\n>_").Should().Be("CLOAD\n");
        typing.Next("Memory Size?\nREADY\n>CLOAD").Should().BeNull();
        typing.Next("Memory Size?\nREADY\n>CLOAD\nREADY\n>_").Should().Be("RUN\n");
        typing.Done.Should().BeTrue();
    }

    /// <summary>
    ///  A disk of up to 360K starts an IBM PC, one of 720K a Tandy 1000, one of 1.2 MB a PC AT and one of 1.44 MB a
    ///  286 clone: MS-DOS's by its file system, and one that says nothing of itself by its length.
    /// </summary>
    [TestMethod]
    public void MsDosDisksStartTheMachineThatReadsThem()
    {
        byte[] dos = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-720"), ".img");
        StartFile.Best(Write("dos.img", dos))?.Machine.Id.Should().Be("tandy1000");
        byte[] small = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos"), ".img");
        StartFile.Best(Write("small.img", small))?.Machine.Id.Should().Be("ibmpc");
        StartFile.Best(Write("booter.img", new byte[360 * 1024]))?.Machine.Id.Should().Be("ibmpc");
        byte[] at = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-1200"), ".img");
        StartFile.Best(Write("at.img", at))?.Machine.Id.Should().Be("ibmpcat");
        StartFile.Best(Write("atbooter.img", new byte[1200 * 1024]))?.Machine.Id.Should().Be("ibmpcat");
        byte[] high = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-1440"), ".img");
        StartFile.Best(Write("high.img", high))?.Machine.Id.Should().Be("clone286");
        StartFile.Best(Write("highbooter.img", new byte[1440 * 1024]))?.Machine.Id.Should().Be("clone286");
        StartFile.Best(Write("dos.td0", TelediskTests.PackedDisk(dos)))?.Machine.Id.Should().Be("tandy1000");
        byte[] packed = TelediskTests.PackedDisk(high);
        packed.Length.Should().BeLessThan(737_280);
        StartFile.Best(Write("high.td0", packed))?.Machine.Id.Should().Be("clone286");
    }

    /// <summary>
    ///  An MSX's tape and cartridge are told from other machines' by how they start.
    /// </summary>
    [TestMethod]
    public void AnMsxFileGoesByItsStart()
    {
        byte[] tape = [0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74, .. new byte[24]];
        StartFile.Best(Write("game.cas", tape))?.Machine.Id.Should().Be("msx");
        StartFile.Best(Write("game.rom", [.. "AB"u8, .. new byte[0x1FFE]]))?.Machine.Id.Should().Be("msx");
        byte[] second = [.. new byte[0x4000], .. "AB"u8, .. new byte[0x3FFE]];
        StartFile.Best(Write("second.rom", second))?.Machine.Id.Should().Be("msx");
        byte[] disk = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dsk");
        StartFile.Best(Write("dos.dsk", disk))?.Machine.Id.Should().Be("msx");
        byte[] track = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx-360"), ".dmk");
        StartFile.Best(Write("dos.dmk", track))?.Machine.Id.Should().Be("msx");
        LoadScript.For(Machine("msx"), StartKind.Tape, Write("other.cas", tape)).Should().BeNull("the tape doesn't tell");
    }

    /// <summary>
    ///  A ZX81's or ZX80's program goes to its machine by its extension and the end it says it has, and a tape of one
    ///  by its first block.
    /// </summary>
    [TestMethod]
    public void AZx81FileGoesByItsProgram()
    {
        foreach ((string extension, string machine) in ((string, string)[])[("p", "zx81"), ("p81", "zx81"), ("o", "zx80")])
        {
            byte[] program = Zx81TapeTests.Program(extension.ToUpperInvariant());
            string file = Write($"game.{extension}", program);
            StartFileChoice choice = StartFile.Best(file) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be(machine);
            choice.Kind.Should().Be(StartKind.Executable);
            StartFile.Configuration(choice, file)["executable"]?.GetValue<string>().Should().Be(file);

            // Some other program's object or Pascal file.
            StartFile.Best(Write($"other.{extension}", program[..^1])).Should().BeNull();
        }

        SpectrumTape tape = new();
        Zx81Tape.Append(tape, Zx81TapeTests.Program("P81"));
        StartFileChoice best = StartFile.Best(Write("zx81.tzx", tape.ToTzx())) ?? throw new AssertFailedException("No machine.");
        (best.Machine.Id, best.Kind).Should().Be(("zx81", StartKind.Tape));
        Script("zx81", StartKind.Tape, "zx81.tzx").Command.Should().Be("LOAD \"\"");
        Script("zx80", StartKind.Tape, "zx80.tzx").Command.Should().Be("LOAD");
        tape = new();
        Zx81Tape.Append(tape, Zx81TapeTests.Program("O"));
        StartFile.Best(Write("zx80.tzx", tape.ToTzx()))?.Machine.Id.Should().Be("zx80");
    }

    /// <summary>
    ///  A Jupiter Ace's tape goes to it by its first header, in either format, and its command has the first file's name.
    ///  Its snapshots go on where they were saved.
    /// </summary>
    [TestMethod]
    public void AJupiterAceFileGoesByItsHeader()
    {
        byte[] image = JupiterAceTapeTests.Tape("game", isDictionary: true);
        byte[] tzx = SpectrumTapeCodec.LoadAce(image).Tape.ToTzx();
        foreach (string path in (ReadOnlySpan<string>)[Write("ace.tap", image), Write("ace.tzx", tzx)])
        {
            (StartFile.Best(path)?.Machine.Id).Should().Be("jupiterace");
            Script("jupiterace", StartKind.Tape, path).Command.Should().Be("LOAD game");
        }

        StartFileChoice choice = StartFile.Best(Write("game.ace", [0xED, 0])) ?? throw new AssertFailedException("No machine.");
        (choice.Machine.Id, choice.Kind).Should().Be(("jupiterace", StartKind.Executable));
    }

    /// <summary>
    ///  A Spectrum's tape is told from a Commodore's of the same extension by its first block, and its snapshots go on
    ///  where they were saved.
    /// </summary>
    [TestMethod]
    public void ASpectrumFileGoesByItsStart()
    {
        string tap = Write("game.tap", SpectrumDebugTargetTests.BasicTape());
        StartFile.Best(tap)?.Machine.Id.Should().Be("spectrum");
        Script("spectrum", StartKind.Tape, tap).Command.Should().Be("LOAD \"\"");
        Script("spectrum128", StartKind.Tape, tap).Command.Should().Be("Tape Loader");
        Script("spectrumplus2", StartKind.Tape, tap).Command.Should().Be("Tape Loader");
        StartFile.Best(Write("other.tap", [.. "C64-TAPE-RAW"u8, .. new byte[8]]))?.Machine.Id.Should().Be("c64");
        StartFile.Best(Write("game.tzx", [.. "ZXTape!"u8, 0x1A, 1, 20]))?.Machine.Id.Should().Be("spectrum");
        string snapshot = Write("game.z80", new byte[40]);
        StartFileChoice choice = StartFile.Best(snapshot) ?? throw new AssertFailedException("No machine.");
        choice.Kind.Should().Be(StartKind.Executable);
        ((string?)StartFile.Configuration(choice, snapshot)["executable"]).Should().Be(snapshot);
    }

    /// <summary>
    ///  A disk with one BASIC program is run by its name, and one with several leaves the choice to the person.
    /// </summary>
    [TestMethod]
    public void AColorDiskWithOneProgramRunsIt()
    {
        byte[] program = RsDosDisk.BasicFile([0, 0]);
        string one = Write("one.dsk", RsDosDisk.Create([("GAME", "BAS", RsDosDisk.Basic, false, program), ("CODE", "BIN", RsDosDisk.MachineLanguage, false, [1])]));
        Script("coco3", StartKind.Disk, one).Command.Should().Be("RUN\"GAME.BAS\"");
        string two = Write("two.dsk", RsDosDisk.Create([("A", "BAS", RsDosDisk.Basic, false, program), ("B", "BAS", RsDosDisk.Basic, false, program)]));
        LoadScript.For(Machine("coco3"), StartKind.Disk, two).Should().BeNull();
    }

    /// <summary>
    ///  An Atari's boot tape starts with START held and no BASIC; one of a program is loaded by BASIC.
    /// </summary>
    [TestMethod]
    public void AnAtariTapeBootsOrLoads()
    {
        byte[] boot = [0, 1, 0, 6, 0, 6, 0x18, 0x60];
        string path = Write("boot.cas", AtariTapeBuilder.BootTape(boot).ToCas());
        JsonObject configuration = StartFile.Configuration(new(Machine("atari800xl"), StartKind.Tape), path);
        ((bool?)configuration["boot"]).Should().Be(expected: true);
        ((string?)configuration["basicCartridge"]).Should().Be("none");
        LoadScript.For(Machine("atari800xl"), StartKind.Tape, path).Should().BeNull();

        path = Write("list.cas", new AtariTape(AtariTapeBuilder.File([.. "10 PRINT \"HELLO\""u8])).ToCas());
        LoadScript.AtariTapeKind(path).Should().BeNull("LIST writes text");
        path = Write("basic.cas", new AtariTape(AtariTapeBuilder.File(new byte[20])).ToCas());
        StartFile.Configuration(new(Machine("atari800xl"), StartKind.Tape), path).ContainsKey("boot").Should().BeFalse();
        Script("atari800xl", StartKind.Tape, path).Command.Should().Be("CLOAD");
    }

    /// <summary>
    ///  A .zip file's images are listed without what else is in it, and copied out once under their own names.
    /// </summary>
    [TestMethod]
    public void AnImageOpensFromAZipFile()
    {
        string archive = Path.Join(s_root, "games.zip");
        using (ZipArchive zip = ZipFile.Open(archive, ZipArchiveMode.Create))
        {
            foreach (string name in (string[])["readme.txt", "disks/one.d64", "../../two.d64", "__MACOSX/disks/._one.d64"])
            {
                using Stream entry = zip.CreateEntry(name).Open();
                entry.WriteByte((byte)name.Length);
            }
        }

        ArchivedImages.List(archive).Should().Equal("disks/one.d64", "../../two.d64");
        string folder = Path.Join(s_root, "Unzipped");
        string copy = ArchivedImages.Extract(archive, "../../two.d64", folder);
        Path.GetFileName(copy).Should().Be("two.d64");
        Path.GetFullPath(copy).Should().StartWith(Path.GetFullPath(folder));
        File.WriteAllBytes(copy, [1, 2, 3]);
        ArchivedImages.Extract(archive, "../../two.d64", folder).Should().Be(copy);
        File.ReadAllBytes(copy).Should().Equal([1, 2, 3], "what was saved to it stays");
        FluentActions.Invoking(() => ArchivedImages.List(Write("bad.zip", [1, 2, 3]))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A KryoFlux capture, a file for each track, is one image of a .zip file's, and is copied out with all its
    ///  tracks.
    /// </summary>
    [TestMethod]
    public void AKryoFluxCaptureIsOneImage()
    {
        string archive = Path.Join(s_root, "capture.zip");
        using (ZipArchive zip = ZipFile.Open(archive, ZipArchiveMode.Create))
        {
            string[] names = ["one/track00.0.raw", "one/track01.0.raw", "two/track00.0.raw", "photo.raw"];
            foreach (string name in names)
            {
                using Stream entry = zip.CreateEntry(name).Open();
                entry.WriteByte((byte)name[0]);
            }
        }

        ArchivedImages.List(archive).Should().Equal("one/track00.0.raw", "two/track00.0.raw");
        string copy = ArchivedImages.Extract(archive, "one/track00.0.raw", Path.Join(s_root, "Captures"));
        string folder = Path.GetDirectoryName(copy) ?? "";
        Directory.EnumerateFiles(folder).Select(Path.GetFileName).Should().BeEquivalentTo("track00.0.raw", "track01.0.raw");
        File.ReadAllBytes(copy).Should().Equal((byte)'o');
        ArchivedImages.Extract(archive, "one/track00.0.raw", Path.Join(s_root, "Captures")).Should().Be(copy);
    }

    /// <summary>
    ///  The machines for a file start with those used lately, and the rest are grouped by their family.
    /// </summary>
    [TestMethod]
    public void TheMachinesForAFileAreGrouped()
    {
        IReadOnlyList<StartFileChoice> choices = StartFile.Choices("disk.dsk");
        IReadOnlyList<QuickPickItem<StartFileChoice>> items = MachinePane.MachineItems(choices, [Machine("kaypro2")], "dsk");
        QuickPickItem<StartFileChoice>[] machines = [.. items.Where(item => item.Value is not null)];
        machines.Should().HaveCount(choices.Count);
        (machines[0].Value?.Machine.Id).Should().Be("kaypro2");
        machines[0].Group.Should().BeNull();
        machines[1..].Where(item => item.Group == "TRS-80 Model I, III and 4").Should().HaveCountGreaterThan(1);
    }

    /// <summary>
    ///  A folder of ROM files is kept once it has a machine's, and serves each machine whose ROMs it has, from the
    ///  machine's next start.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void RomFoldersServeEveryMachine()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");

        // Neither the cache's dumps nor the variable's, which this PC may have, serve the machine before its folder does.
        string[] variables = ["RETROCORE_CACHE", "RETROCORE_MAC_ROMS"];
        string?[] before = [.. variables.Select(Environment.GetEnvironmentVariable)];
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", Path.Join(root, "cache"));
        Environment.SetEnvironmentVariable("RETROCORE_MAC_ROMS", value: null);
        string empty = Directory.CreateDirectory(Path.Join(root, "empty")).FullName;
        string ti = Directory.CreateDirectory(Path.Join(root, "ti")).FullName;
        string mac = MacDebugTargetTests.RomFolder();
        try
        {
            JsonObject configuration = MachineCatalog.Configuration(Machine("mac128k"));
            using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
            session.AddRomFolder(empty).Should().BeEmpty();
            session.RomFolders.Should().BeEmpty();

            Ti99DebugTargetTests.WriteOriginalRoms(ti);
            session.AddRomFolder(ti).Should().ContainSingle().Which.Id.Should().Be("ti99-4");
            session.AddRomFolder(mac).Should().Contain(Machine("mac128k")).And.NotContain(Machine("ti99-4"));
            session.RomFolders.Should().Equal(ti, mac);

            // The machine on show was built before, so it takes them as it starts.
            session.Host.RomFolders.Should().BeEmpty();
            session.Host.Hardware().Single(row => row.Id == "rom").Description.Should().StartWith("The SDK's build");
            session.Host.SoundOn = false;
            session.Start();
            session.Host.RomFolders.Should().Equal(ti, mac);
            session.Host.Hardware().Single(row => row.Id == "rom").Description.Should().StartWith("MAME's", "it runs the dumps");
            session.Stop();

            // Its settings can change though it runs only on that folder's dumps.
            MachineChoice roms = new("roms", "ROMs", [new("Dumps", Value: "dumps"), new("Any", Value: "auto")], Default: "auto");
            session.SetSetting(roms, "dumps");
            session.SetSetting(roms, "auto");
            session.RemoveRomFolder(ti);
            session.RomFolders.Should().Equal(mac);
        }
        finally
        {
            for (int i = 0; i < variables.Length; i++) { Environment.SetEnvironmentVariable(variables[i], before[i]); }
            Directory.Delete(root, recursive: true);
            Directory.Delete(mac, recursive: true);
        }
    }

    /// <summary>
    ///  A ProDOS disk that starts GS/OS opens in an Apple IIgs, and a hard disk in a Macintosh Plus when it is one's.
    /// </summary>
    [TestMethod]
    public void HardDisksOpenInTheirMachines()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-open-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            byte[] image = MediaExplorerFixtures.ProDos(1600);
            string path = Path.Join(folder, "disk.hdv");
            File.WriteAllBytes(path, image);
            StartFile.Best(path)?.Machine.Id.Should().Be("apple2-iie-enhanced");
            image = Volume(image).MakeDirectory("SYSTEM");
            image = Volume(image).Write("SYSTEM/START.GS.OS", [1, 2, 3]);
            File.WriteAllBytes(path, image);
            StartFile.Best(path)?.Machine.Id.Should().Be("apple2gs");

            path = Path.Join(folder, "disk.hda");
            image = new byte[2048];
            File.WriteAllBytes(path, image);
            StartFile.Refusal(path).Should().BeNull();
            StartFile.Best(path).Should().BeNull("it could be an Atari ST's");
            "ER"u8.CopyTo(image);
            File.WriteAllBytes(path, image);
            StartFile.Best(path).Should().Be(new StartFileChoice(Machine("macplus"), StartKind.HardDisk));
            using (FileStream large = File.OpenWrite(path)) { large.SetLength(80 * 1024 * 1024); }

            StartFile.Best(path)?.Machine.Id.Should().Be("macplus", "however large it is");
            JsonObject configuration = StartFile.Configuration(new(Machine("macplus"), StartKind.HardDisk), path);
            configuration["hardDisks"]?[0]?.GetValue<string>().Should().Be(path);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static IDirectoryVolume Volume(byte[] image) =>
            (IDirectoryVolume)MediaRecognizer.Read(image, "hdv").SelectMany(reading => reading.Volumes).First();
    }

    /// <summary>
    ///  An Atari's drives are added to it, and those its disks are in stay; a Model 4 has its own but for a tape.
    /// </summary>
    [TestMethod]
    public void MachinesGetTheirDiskDrives()
    {
        MachineChoice drives = Machine("atari800xl").Choices.First(choice => choice.Option == "diskDrives");
        JsonObject configuration = MachineCatalog.Configuration(Machine("atari800xl"));
        MachineCatalog.Value(drives, configuration).Should().Be(0);
        configuration["diskDrives"] = 2;
        using (MachineHost host = new(configuration, saved: null))
        {
            host.DeviceStates().Count(drive => drive.Kind == DeviceKind.FloppyDrive).Should().Be(2);
        }

        configuration = MachineCatalog.Configuration(Machine("atari800xl"), StartKind.Disk, "game.atr");
        MachineCatalog.Value(drives, configuration).Should().Be(1);

        CatalogMachine model4 = Machine("trs80-model4");
        ((bool?)MachineCatalog.Configuration(model4)["diskController"]).Should().Be(expected: true);
        MachineCatalog.Configuration(model4, StartKind.Tape, "tape.cas").ContainsKey("diskController").Should().BeFalse();
    }

    /// <summary>
    ///  What the person paused stays paused after the pauses the app makes for itself.
    /// </summary>
    [TestMethod]
    public void APausedMachineStaysPaused()
    {
        using MachineHost host = new(MachineCatalog.Configuration(Machine("apple1")), saved: null);
        host.SoundOn = false;
        host.Start();
        host.TogglePause();
        host.Pause();
        host.Resume();
        host.Paused.Should().BeTrue();
        Thread.Sleep(100);
        ulong at = host.CycleCount;
        Thread.Sleep(200);
        host.CycleCount.Should().Be(at);
        host.TogglePause();
        SpinWait.SpinUntil(() => host.CycleCount > at, TimeSpan.FromSeconds(10)).Should().BeTrue();
    }

    private static CatalogMachine Machine(string id) => MachineCatalog.ById(id) ?? throw new AssertFailedException(id);

    private static LoadScript Script(string machine, StartKind kind, string path) =>
        LoadScript.For(Machine(machine), kind, path) ?? throw new AssertFailedException("No script.");

    // A Color BASIC tape: a name block, a data block and an end block.
    private static byte[] ColorTape(byte type, byte[] data)
    {
        byte[] name = [.. "CODE    "u8, type, 0, 0, 0x30, 0, 0x30, 0];
        byte[] leader = [.. Enumerable.Repeat((byte)0x55, 128)];
        return [.. leader, .. Block(0, name), .. leader, .. Block(1, data), .. Block(0xFF, [])];

        static byte[] Block(byte kind, byte[] data) =>
            [0x55, 0x3C, kind, (byte)data.Length, .. data, (byte)(kind + data.Length + data.Sum(value => value)), 0x55];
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
        StartupRun typing = new(Script("c64", choice.Kind, path));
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

        IReadOnlyList<QuickPickItem<OpenChoice>> items = MachinePane.OpenItems(host, "My machine", StartFile.Best(apple), apple);
        QuickPickItem<OpenChoice>[] drives = [.. items.TakeWhile(item => item.Value?.Drive is not null)];
        drives.Should().HaveCount(2);
        drives[0].Description.Should().Be("replaces disk.dsk");
        drives[1].Description.Should().Be("empty");
        items.Skip(2).Select(item => item.Value).Should().Equal(
            new OpenChoice(Drive: null, StartFile.Best(apple)),
            new OpenChoice(Drive: null, Start: null));

        items = MachinePane.OpenItems(host, "My machine", StartFile.Best(commodore), commodore);
        items.Where(item => item.Value?.Drive is not null).Should().BeEmpty();
        items[0].Label.Should().StartWith("Start Commodore 64");

        // A hard disk goes on a Macintosh's port, or starts a machine picked for it.
        CatalogMachine mac = MachineCatalog.ById("macplus") ?? throw new AssertFailedException("No Macintosh.");
        string hard = Write("hard.hda", new byte[512]);
        StartFile.Refusal(hard).Should().BeNull();
        MachinePane.OpenItems(host, "My machine", best: null, hard).Should().BeEmpty();
        JsonObject withDisk = MachineCatalog.Configuration(mac);
        string roms = MacDebugTargetTests.RomFolder();
        try
        {
            withDisk["romDirectory"] = roms;
            withDisk["hardDisks"] = new JsonArray(hard);
            using MachineHost macHost = new(withDisk, saved: null);
            MachinePane.OpenItems(macHost, "My Macintosh", best: null, hard).Should().NotBeEmpty()
                .And.OnlyContain(item => item.Label.StartsWith("Insert in") || item.Label == "Start a Machine with It...");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }

        string either = Write("either.rom", new byte[8192]);
        StartFile.Best(either).Should().BeNull();
        MachinePane.OpenItems(host, "My machine", best: null, either).Should().BeEmpty("there is only a machine to choose");
    }

    /// <summary>
    ///  Ctrl with =, - and 0 zooms from where it is, in either window; a pane too narrow for its columns keeps
    ///  the names.
    /// </summary>
    [TestMethod]
    public void ZoomKeysAndNarrowPanes()
    {
        DesktopSettings settings = DesktopSettings.Load(path: null);
        settings.Scale.Should().Be(1);
        settings.Zoom = 150;
        settings.Scale.Should().Be(1.5);
        settings.ZoomFor(Key.OemPlus, KeyModifiers.Control).Should().Be(175);
        settings.ZoomFor(Key.Subtract, KeyModifiers.Control).Should().Be(125);
        settings.ZoomFor(Key.D0, KeyModifiers.Control).Should().Be(100);
        settings.ZoomFor(Key.D0, KeyModifiers.None).Should().BeNull();
        settings.ZoomFor(Key.D0, KeyModifiers.Control | KeyModifiers.Alt).Should().BeNull("a German keyboard's AltGr+0 types }");
        settings.ZoomFor(Key.S, KeyModifiers.Control).Should().BeNull();

        settings.Zoom = 110;
        settings.NextZoom(larger: true).Should().Be(125, "a typed zoom steps to the ones offered");
        settings.NextZoom(larger: false).Should().Be(100);
        settings.Zoom = DesktopSettings.MaximumZoom;
        settings.NextZoom(larger: true).Should().Be(300);
        settings.Zoom = DesktopSettings.MinimumZoom;
        settings.NextZoom(larger: false).Should().Be(50);

        DesktopSettings.ReadZoom("110").Should().Be(110);
        DesktopSettings.ReadZoom(" 110 %").Should().Be(110);
        DesktopSettings.ReadZoom("1000%").Should().Be(300);
        DesktopSettings.ReadZoom("5").Should().Be(50);
        DesktopSettings.ReadZoom("big").Should().BeNull();
        DesktopSettings.ReadZoom("").Should().BeNull();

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
