// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using Retrocore.Media.Sinclair;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The ZX Interface 1 and its Microdrives, run by its own ROM: its <c>FORMAT</c>, <c>SAVE</c>, <c>CAT</c>,
///  <c>LOAD</c> and <c>ERASE</c>.
/// </summary>
/// <remarks>
///  <para>
///   The ROMs are MAME's <c>spectrum_intf1</c> set, unzipped in its folder in <c>RETROCORE_SPECTRUM_ROMS</c>, or the
///   SDK's builds without it. The cartridges are the TOSEC collection's, in <c>RETROCORE_SPECTRUM_MICRODRIVES</c> or
///   <c>spectrum-microdrives</c> (<see cref="TestMedia"/>). The test that needs them is skipped without them.
///  </para>
/// </remarks>
[TestClass]
public class SpectrumInterface1Tests
{
    private const string Copyright = "\u007F 1982 Sinclair Research Ltd";

    /// <summary>
    ///  Each version of the ROM formats a cartridge, saves a program on it, lists it, loads it back from its image in the
    ///  other drive, and erases it.
    /// </summary>
    /// <param name="version">The ROM's version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void FormatsSavesListsAndLoads(int version)
    {
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(SpectrumModel.Spectrum48K, version);
        MicrodriveCartridge cartridge = new();
        interface1.Drives[0].Insert(cartridge);
        Extended(machine, SpectrumKey.D0, "\"m\";1;\"before\"\r");
        Report(machine).Should().Be("0 OK, 0:1");
        Extended(machine, SpectrumKey.D0, "\"m\";1;\"test\"\r");
        Report(machine).Should().Be("0 OK, 0:1");
        cartridge.ToImage().AsSpan().IndexOf("before"u8).Should().Be(-1, "the second FORMAT comes round over all of the first");
        cartridge.IsDirty.Should().BeTrue();
        MicrodriveCartridge.FileNames(cartridge.ToImage()).Should().NotContain("prog");

        Command(machine, "10p6*7\r");
        Command(machine, "s*\"m\";1;\"prog\"\r");
        Report(machine).Should().Be("0 OK, 0:1");
        MicrodriveCartridge.FileNames(cartridge.ToImage()).Should().Contain("prog");
        List(machine, 1).Should().StartWith(["test", "prog"]).And.HaveCount(3);
        int free = Free(machine);
        free.Should().BeInRange(120, 127, "the ROM fits this many K on the longest tape");

        // The image has all that the ROM recorded: another machine reads the same from it, in its second drive.
        (SpectrumMachine other, SpectrumInterface1 second) = Boot(SpectrumModel.Spectrum48K, version);
        second.Drives[1].Insert(MicrodriveCartridge.Read(cartridge.ToImage()));
        List(other, 2).Should().StartWith(["test", "prog"]);
        Free(other).Should().Be(free);
        Command(other, "j*\"m\";2;\"prog\"\r");
        Report(other).Should().Be("0 OK, 0:1");
        Command(other, "r\r");
        SpectrumMachineTests.ScreenText(other, 0).Should().Be("42");

        Extended(other, SpectrumKey.D7, "\"m\";2;\"prog\"\r");
        Report(other).Should().Be("0 OK, 0:1");
        List(other, 2).Should().Contain("test").And.NotContain("prog");
        Free(other).Should().BeInRange(free, free + 1, "a sector is half a K");
        Command(other, "j*\"m\";2;\"prog\"\r");
        Report(other).Should().StartWith("File not found");
    }

    /// <summary>
    ///  A 128's BASIC has the interface's commands too, and its first <c>RUN</c> starts the program named run.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">The ROM's version.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum128, 1)]
    [DataRow(SpectrumModel.Spectrum128, 2)]
    [DataRow(SpectrumModel.Plus2, 2)]
    public void A128UsesIt(SpectrumModel model, int version)
    {
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(model, version);
        MicrodriveCartridge cartridge = new();
        interface1.Drives[0].Insert(cartridge);
        ChooseBasic(machine);
        Command(machine, "format \"m\";1;\"test\"\r");
        Report(machine).Should().Be("0 OK, 0:1");
        Leave();
        Command(machine, "10 print 6*7\r");
        Command(machine, "save *\"m\";1;\"run\" line 10\r");
        Report(machine).Should().Be("0 OK, 0:1");
        MicrodriveCartridge.FileNames(cartridge.ToImage()).Should().Contain("run");

        machine.Reset();
        Seconds(machine, 4);
        ChooseBasic(machine);
        Command(machine, "run\r");
        SpectrumMachineTests.ScreenText(machine, 0).Should().Be("42");

        // A key goes from the report back to the editor.
        void Leave()
        {
            Command(machine, "\r");
            Seconds(machine, 1);
        }
    }

    /// <summary>
    ///  Each version of the ROM sends a listing on the serial port, as text on the <c>"t"</c> channel, and saves a program
    ///  there, which another machine loads as its other end sends it.
    /// </summary>
    /// <param name="version">The ROM's version.</param>
    /// <param name="model">The model.</param>
    /// <param name="baud">The rate, which <c>FORMAT</c> sets when it isn't the one that the ROM starts with.</param>
    [TestMethod]
    [DataRow(1, SpectrumModel.Spectrum48K, 9600)]
    [DataRow(1, SpectrumModel.Spectrum48K, 19_200)]
    [DataRow(1, SpectrumModel.Spectrum128, 300)]
    [DataRow(2, SpectrumModel.Spectrum48K, 9600)]
    [DataRow(2, SpectrumModel.Spectrum48K, 110)]
    [DataRow(2, SpectrumModel.Spectrum48K, 19_200)]
    [DataRow(2, SpectrumModel.Spectrum128, 9600)]
    [DataRow(2, SpectrumModel.Spectrum128, 19_200)]
    public void TheSerialPortSendsAndTakes(int version, SpectrumModel model, int baud)
    {
        bool is48 = model == SpectrumModel.Spectrum48K;
        (SpectrumMachine machine, SpectrumSerialPort port) = Start();
        Type(machine, is48 ? "10p6*7\r" : "10 print 6*7\r");
        Word(machine, SpectrumKey.D4, "open #", "4;\"t\"\r");
        Type(machine, is48 ? "k#4\r" : "list #4\r");
        string listing = Encoding.ASCII.GetString(port.Device.Held);
        listing.Trim().Should().StartWith("10").And.EndWith("PRINT 6*7");
        listing.Should().EndWith("\r\n");
        Type(machine, is48 ? "s*\"b\"\r" : "save *\"b\"\r");
        port.FramingErrors.Should().Be(0);
        byte[] program = port.Device.Held[listing.Length..].ToArray();
        program.Should().StartWith([0], "the header's first byte says that it is a program");

        (SpectrumMachine other, SpectrumSerialPort second) = Start();
        second.Send(program);
        Seconds(other, 1);
        second.Pending.Should().Be(program.Length, "the ROM doesn't take any yet");
        Type(other, is48 ? "j*\"b\"\r" : "load *\"b\"\r");
        second.Pending.Should().Be(0);
        Type(other, is48 ? "r\r" : "run\r");
        SpectrumMachineTests.ScreenText(other, 0).Should().Be("42");

        (SpectrumMachine Machine, SpectrumSerialPort Port) Start()
        {
            (SpectrumMachine started, SpectrumInterface1 interface1) = Boot(model, version);
            interface1.Serial.BaudRate = baud;
            if (!is48) { ChooseBasic(started); }
            if (baud != SpectrumSerialPort.DefaultBaudRate)
            {
                Word(started, SpectrumKey.D0, "format ", $"\"b\";{baud}\r");
            }

            return (started, interface1.Serial);
        }

        // A keyword of the interface's and the rest of its line.
        void Word(SpectrumMachine on, SpectrumKey key, string word, string rest)
        {
            if (is48) { Extended(on, key, rest); }
            else { Type(on, word + rest); }
        }

        // Types a line and waits for 40 characters' time. A 128 takes a key after a report before the next line.
        void Type(SpectrumMachine on, string line)
        {
            Command(on, line);
            Seconds(on, 440.0 / baud);
            if (is48 || char.IsDigit(line[0])) { return; }
            if (line.StartsWith("run", StringComparison.Ordinal)) { return; }
            Command(on, "\r");
        }
    }

    /// <summary>
    ///  An Epson prints what <c>LPRINT</c> sends, and its port takes nothing from the host.
    /// </summary>
    /// <param name="model">The model, whose own BASIC it is.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K)]
    [DataRow(SpectrumModel.Spectrum128)]
    public void APrinterTakesWhatBasicPrints(SpectrumModel model)
    {
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(model, 2);
        SerialPrinterInterface board = new(machine.Bus.Ula.Timing.ClockHertz, "a test", isBuiltIn: true);
        Mx80Printer printer = new(board.Port.TicksPerSecond, "a test", "printer");
        board.Port.Connect(printer);
        interface1.Serial.Connect(board);
        machine.Devices.Select(device => device.Id).Should().EndWith(["serial", "printer"]);
        if (model == SpectrumModel.Spectrum48K)
        {
            Extended(machine, SpectrumKey.D4, "3;\"t\"\r");
            machine.Bus.Typing.Type(SpectrumKey.ExtendMode);
            machine.Bus.Typing.Type('c');
            Command(machine, "\"Hello\"\r");
        }
        else
        {
            ChooseBasic(machine);
            Command(machine, "open #3;\"t\"\r");
            Command(machine, "\r");
            Command(machine, "lprint \"Hello\"\r");
        }

        interface1.Serial.FramingErrors.Should().Be(0);
        interface1.Serial.Device.Held.Length.Should().Be(0);
        string path = Path.Join(Path.GetTempPath(), $"retrocore-if1-{Guid.NewGuid():N}.txt");
        try
        {
            MediaActions.Device(board.Device, "record", new() { ["path"] = path });
            MediaActions.Device(board.Device, "eject", []);
            File.ReadAllText(path).Trim().Should().Be("Hello");
        }
        finally
        {
            File.Delete(path);
        }

        Action send = () => interface1.Serial.Send("no"u8);
        send.Should().Throw<InvalidOperationException>();
        Action second = () => interface1.Serial.Connect(board);
        second.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The ROM sends a character only while the printer is ready.
    /// </summary>
    /// <param name="version">The ROM's version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void TheRomWaitsForAPrinter(int version)
    {
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(SpectrumModel.Spectrum48K, version);
        SerialPrinterInterface board = new(machine.Bus.Ula.Timing.ClockHertz, "a test", isBuiltIn: true);
        SwitchedPrinter printer = new();
        board.Port.Connect(printer);
        interface1.Serial.Connect(board);
        Extended(machine, SpectrumKey.D4, "4;\"b\"\r");
        printer.Lines = PrinterLines.Busy;
        Command(machine, "p#4;\"Hello\"\r");
        printer.Taken.Should().BeEmpty();
        Report(machine).Should().NotContain("OK", "the ROM still waits to send the second character");
        printer.Lines = PrinterLines.None;
        Seconds(machine, 1);
        printer.Taken.Should().Equal("Hello\r"u8.ToArray());
        Report(machine).Should().Be("0 OK, 0:1");
    }

    /// <summary>
    ///  A cartridge without its tab is only read, and an empty drive has none.
    /// </summary>
    [TestMethod]
    public void AProtectedCartridgeIsOnlyRead()
    {
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(SpectrumModel.Spectrum48K, 2);
        MicrodriveUnit drive = interface1.Drives[0];
        MicrodriveCartridge cartridge = new();
        drive.Insert(cartridge);
        Extended(machine, SpectrumKey.D0, "\"m\";1;\"test\"\r");
        drive.SetWriteProtected(writeProtected: true);
        byte[] image = cartridge.ToImage();
        image[^1].Should().Be(1);

        Command(machine, "s*\"m\";1;\"prog\"\r");
        Report(machine).Should().StartWith("Drive 'write' protected");
        cartridge.ToImage().Should().Equal(image);
        List(machine, 1).Should().StartWith("test");

        Command(machine, "s*\"m\";2;\"prog\"\r");
        Report(machine).Should().StartWith("Microdrive not present");
        drive.IsMoving.Should().BeFalse("the ROM stops the motors");
        drive.Activity.Should().Be(DeviceActivity.Idle);
    }

    /// <summary>
    ///  Real cartridges list all their files, though their images have zeros for the sectors that the tapes haven't, some
    ///  before the others.
    /// </summary>
    /// <param name="file">The image.</param>
    /// <param name="name">The cartridge's name.</param>
    [TestMethod]
    [DataRow("Masterfile (1982)(Campbell Systems).mdr", "masterfile")]
    [DataRow("Tascopy (1984)(Tasman).mdr", "tasman")]
    [DataRow("Vino File (1985)(Dominic, Peter).mdr", "vino file")]
    [DataRow("Alkatraz Development Cartridges - Assembler Sources (19xx)(-).mdr", "ASSEM 128")]
    [DataRow("Alkatraz Development Cartridges - Master Prog Inst. (19xx)(-).mdr", "MASTER")]
    public void RealCartridgesList(string file, string name)
    {
        string path = TestMedia.PathIn("RETROCORE_SPECTRUM_MICRODRIVES", "spectrum-microdrives", file);
        if (!File.Exists(path)) { throw new AssertInconclusiveException($"The cartridge {path} is not there."); }
        byte[] image = File.ReadAllBytes(path);
        (SpectrumMachine machine, SpectrumInterface1 interface1) = Boot(SpectrumModel.Spectrum48K, 2);
        interface1.Drives[0].Insert(MicrodriveCartridge.Read(image));
        List(machine, 1)[..^1].Should().Equal([name, .. MicrodriveCartridge.FileNames(image)]);
    }

    /// <summary>
    ///  The ROM comes in as an instruction is read at <c>$0008</c> and <c>$1708</c>, but not data, and goes out after one at
    ///  <c>$0700</c>; and it is in the ROM's place twice.
    /// </summary>
    [TestMethod]
    public void TheRomPagesByFetches()
    {
        // The Spectrum's ROM reads $0008, then jumps to $1708; the interface's RET is at $0700.
        byte[] rom = new byte[SpectrumRoms.RomSize];
        ((byte[])[0x3A, 0x08, 0x00, 0x32, 0x00, 0x80, 0xC3, 0x08, 0x17]).CopyTo(rom, 0);
        rom[0x0701] = 0x76;
        byte[] own = new byte[SpectrumInterface1.RomSize];
        own[0x0008] = 0x55;
        ((byte[])[0x3A, 0x08, 0x20, 0x32, 0x01, 0x80, 0xC3, 0x00, 0x07]).CopyTo(own, 0x1708);
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new SpectrumRoms(rom));
        SpectrumInterface1 interface1 = new(own, drives: 0, machine.Bus.Ula.Timing.ClockHertz);
        machine.AddInterface1(interface1);

        for (int instruction = 0; instruction < 3; instruction++) { machine.StepInstruction(); }
        machine.Processor.Registers.PC.Should().Be(0x1708);
        interface1.IsPagedIn.Should().BeFalse();
        machine.Bus.Read(0x8000).Should().Be(rom[8], "reading data at $0008 doesn't bring the ROM in");
        machine.StepInstruction();
        interface1.IsPagedIn.Should().BeTrue("the instruction itself comes from the ROM");
        machine.Bus.AreaAt(0x2000).Should().Be(SpectrumMemoryArea.Interface1);
        machine.StepInstruction();
        machine.Bus.Read(0x8001).Should().Be(0x55, "A13 doesn't reach the ROM");
        machine.StepInstruction();
        interface1.IsPagedIn.Should().BeTrue();
        machine.StepInstruction();
        interface1.IsPagedIn.Should().BeFalse("the instruction at $0700 is its last");
        machine.StepInstruction();
        machine.Processor.Registers.PC.Should().BeOneOf([0x0701, 0x0702], "HALT is in the Spectrum's ROM");

        machine.Bus.FollowFetch(0x0008, isRead: false);
        interface1.IsPagedIn.Should().BeTrue();
        machine.Reset();
        machine.Bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom);
    }

    /// <summary>
    ///  The interface goes on a machine once, and not on a +2A or +3.
    /// </summary>
    [TestMethod]
    public void ThePlus2AAndPlus3DontTakeIt()
    {
        byte[] rom = new byte[SpectrumRoms.RomSize];
        SpectrumMachine later = new(SpectrumModel.Plus3, new SpectrumRoms(rom, rom, rom, rom));
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new SpectrumRoms(rom));
        machine.AddInterface1(New(SpectrumInterface1.MaximumDrives));
        machine.Devices.Select(device => device.Id).Should().EndWith(["microdrive8", "serial"]);
        foreach (SpectrumMachine refuses in (SpectrumMachine[])[later, machine])
        {
            Action add = () => refuses.AddInterface1(New(2));
            add.Should().Throw<InvalidOperationException>();
        }

        Action nine = () => New(9);
        nine.Should().Throw<ArgumentOutOfRangeException>();
        Action large = () => _ = new SpectrumInterface1(rom, 2, 3_500_000);
        large.Should().Throw<ArgumentException>();

        static SpectrumInterface1 New(int drives) => new(new byte[SpectrumInterface1.RomSize], drives, 3_500_000);
    }

    /// <summary>
    ///  An image's sectors come back from the tape as they were, in their order, whether it is full or most of it is.
    /// </summary>
    /// <param name="sectors">The image's sectors.</param>
    /// <param name="first">The first with something recorded.</param>
    /// <param name="recorded">How many have.</param>
    [TestMethod]
    [DataRow(254, 0, 254)]
    [DataRow(254, 60, 180)]
    [DataRow(254, 3, 20)]
    [DataRow(10, 0, 10)]
    public void ImagesComeBack(int sectors, int first, int recorded)
    {
        byte[] image = Image(sectors, first, recorded);
        MicrodriveCartridge cartridge = MicrodriveCartridge.Read(image);
        cartridge.IsDirty.Should().BeFalse();
        cartridge.IsWriteProtected.Should().BeTrue();
        byte[] saved = cartridge.ToImage();
        saved.Should().HaveCount(image.Length);
        saved[^1].Should().Be(1);
        const int Size = MicrodriveCartridge.SectorSize;
        saved.AsSpan(0, recorded * Size).ToArray().Should().Equal(image.AsSpan(first * Size, recorded * Size).ToArray());
        saved.AsSpan((recorded * Size)..^1).ToArray().Should().OnlyContain(value => value == 0);
        new MicrodriveCartridgeCodec().Encode(cartridge.Snapshot()).Bytes.Should().Equal(saved);
        MicrodriveCartridge.FileNames(image).Should().Equal("file 0", "file 1");
    }

    /// <summary>
    ///  A file of another size isn't an image.
    /// </summary>
    /// <param name="length">The size.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(545)]
    [DataRow(255 * 543)]
    [DataRow((254 * 543) + 2)]
    public void OtherSizesAreRefused(int length)
    {
        Action read = () => MicrodriveCartridge.Read(new byte[length]);
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Makes an image with sectors that all differ, of two files.
    /// </summary>
    /// <param name="sectors">Its sectors.</param>
    /// <param name="first">The first with something recorded.</param>
    /// <param name="recorded">How many have.</param>
    /// <returns>The image, write protected.</returns>
    internal static byte[] Image(int sectors, int first, int recorded)
    {
        byte[] image = new byte[(sectors * MicrodriveCartridge.SectorSize) + 1];
        for (int sector = first; sector < first + recorded; sector++)
        {
            Span<byte> bytes = image.AsSpan(sector * MicrodriveCartridge.SectorSize, MicrodriveCartridge.SectorSize);
            bytes[0] = 1;
            bytes[1] = (byte)(sectors - sector);
            "cartridge "u8.CopyTo(bytes[4..]);
            bytes[18] = 2;
            System.Text.Encoding.ASCII.GetBytes($"file {sector & 1}    ").CopyTo(bytes[19..]);
            int sum = 0;
            foreach (byte value in bytes[15..29]) { sum += value; }
            bytes[29] = (byte)(sum % 255);
            for (int index = 30; index < bytes.Length; index++) { bytes[index] = (byte)((sector * 7) + index); }
        }

        image[^1] = 1;
        return image;
    }

    /// <summary>
    ///  Loads a version of the interface's ROM: its dump, or the SDK's build without one.
    /// </summary>
    /// <param name="version">The version, 1 or 2.</param>
    /// <returns>The ROM.</returns>
    internal static byte[] LoadRom(int version) => FindRom(version)
        ?? SpectrumSdkModules.BuildInterface1(Path.Join(AppContext.BaseDirectory, "Inputs"), version);

    /// <summary>
    ///  Loads the dump of a version of the interface's ROM.
    /// </summary>
    /// <param name="version">The version, 1 or 2.</param>
    /// <returns>The ROM, or null without a dump.</returns>
    internal static byte[]? FindRom(int version)
    {
        string path = Path.Join(
            Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_ROMS"),
            "spectrum_intf1",
            $"if1-{version}.rom");

        return File.Exists(path) ? File.ReadAllBytes(path) : null;
    }

    // A machine with the interface and two drives, at BASIC's copyright line or a 128's menu.
    private static (SpectrumMachine Machine, SpectrumInterface1 Interface1) Boot(SpectrumModel model, int version)
    {
        byte[] rom = LoadRom(version);
        SpectrumMachine machine = new(model, SpectrumMameTraces.LoadRoms(model));
        SpectrumInterface1 interface1 = new(rom, drives: 2, machine.Bus.Ula.Timing.ClockHertz);
        machine.AddInterface1(interface1);
        Seconds(machine, machine.Bus.Is128 ? 4 : 2);
        if (!machine.Bus.Is128) { SpectrumMachineTests.ScreenText(machine, 23).Should().Be(Copyright); }
        return (machine, interface1);
    }

    private static void Seconds(SpectrumMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * machine.Bus.Ula.Timing.ClockHertz));

    // The menu's second line is 128 BASIC.
    private static void ChooseBasic(SpectrumMachine machine)
    {
        machine.Bus.Typing.Type(SpectrumKey.Down);
        Command(machine, "\r");
    }

    // CAT and a drive's number; the lines it shows are above the report.
    private static string[] List(SpectrumMachine machine, int drive)
    {
        Extended(machine, SpectrumKey.D9, $"{drive}\r");
        Report(machine).Should().Be("0 OK, 0:1");
        return
        [
            .. Enumerable.Range(0, 22)
                .Select(row => SpectrumMachineTests.ScreenText(machine, row))
                .Where(line => line.Length > 0)
        ];
    }

    // The K that CAT showed last.
    private static int Free(SpectrumMachine machine) => int.Parse(
        Enumerable.Range(0, 22).Select(row => SpectrumMachineTests.ScreenText(machine, row)).Last(line => line.Length > 0),
        System.Globalization.CultureInfo.InvariantCulture);

    private static string Report(SpectrumMachine machine) => SpectrumMachineTests.ScreenText(machine, 23);

    // A keyword of the interface's, on a number's key in extended mode with SYMBOL SHIFT, and the rest of its line.
    private static void Extended(SpectrumMachine machine, SpectrumKey key, string rest)
    {
        machine.Bus.Typing.Type(SpectrumKey.ExtendMode);
        machine.Bus.Typing.Type(key, SpectrumKey.SymbolShift);
        Command(machine, rest);
    }

    // Types a line, and runs until no motor has run for a second.
    private static void Command(SpectrumMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
        int quiet = 0;
        for (int frame = 0; frame < 100 * 50 && quiet < 50; frame++)
        {
            machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame);
            quiet = machine.Bus.Interface1?.IsTurning == true ? 0 : quiet + 1;
        }

        quiet.Should().Be(50, "the ROM ends the command");
    }
}
