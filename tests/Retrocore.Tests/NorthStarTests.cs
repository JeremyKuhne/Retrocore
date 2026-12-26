// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Media.NorthStar;

namespace Retrocore.Tests;

/// <summary>
///  North Star's single density disk controller: its status, times and data by the MDS-A manual and schematic, its disk
///  images, and on an Altair its waits, launches, and North Star DOS and CP/M booting from its PROM.
/// </summary>
/// <remarks>
///  <para>
///   The boot tests boot the SDK's build of the PROM. They need, in <c>RETROCORE_ALTAIR_DISK</c> or the external test
///   data's <c>altair-disk</c> folder, Mike Douglas's disks for an Altair with an 88-2SIO from deramp.com:
///   <c>ns-dos-5.1-sd.nsi</c> (NSDOS-51-SDC-ALTAIR.NSI) and <c>ns-cpm22b-48k-sd.nsi</c> (CPM22b14-48K-SDC-ALTAIR.NSI).
///   They are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class NorthStarTests
{
    private const ushort StatusA = 0xEB10;
    private const ushort StatusB = 0xEB30;
    private const ushort MotorOn = 0xEB90;
    private const ushort ReadByte = 0xEB50;
    private const ushort StartWrite = 0xEB04;
    private const ushort ResetFlag = 0xEB14;
    private const ushort ResetCard = 0xEB18;
    private const ushort Idle = 0x0000;

    private static string External => Environment.GetEnvironmentVariable("RETROCORE_ALTAIR_DISK")
        ?? Path.Join(ExternalTestData.Root, "altair-disk");

    /// <summary>
    ///  The card answers 1 KB: a PROM's empty place, the boot PROM and the two pages that do things.
    /// </summary>
    [TestMethod]
    public void TheCardAnswersItsKilobyte()
    {
        NorthStarController card = Card();
        card.Answers(0xE7FF).Should().Be(MemoryKind.None);
        card.Answers(0xE800).Should().Be(MemoryKind.Rom);
        card.Answers(0xE900).Should().Be(MemoryKind.Rom);
        card.Answers(0xEA00).Should().Be(MemoryKind.Io);
        card.Answers(0xEB00).Should().Be(MemoryKind.Io);
        card.Answers(0xEC00).Should().Be(MemoryKind.None);
        card.Read(0xE812).Should().Be(0xFF, "the second PROM is an option");
        card.Read(0xE912).Should().Be(0x12);
    }

    /// <summary>
    ///  With a disk turning, a sector starts every 20 ms, its window lasts 96 microseconds, the flag stays until it is
    ///  reset, and the index hole sets the count of sectors.
    /// </summary>
    [TestMethod]
    public void SectorHolesTimeTheStatus()
    {
        NorthStarController card = Card(NorthStarDisk.Blank());
        SelectDrive(card, 1);
        ToSector(card, 0);
        card.Peek(StatusA).Should().Be(0xD1, "the flag, the window, the motors and track 0");
        Run(card, (12 * 16) - 1);
        (card.Peek(StatusA) & 0x40).Should().Be(0x40);
        Run(card, 1);
        (card.Peek(StatusA) & 0x40).Should().Be(0, "the manual's check-out gives 96 microseconds");
        card.Read(ResetFlag);
        card.Peek(StatusA).Should().Be(0x11);

        // The rest of sector 0, and each of the others.
        Run(card, NorthStarController.SectorTicks - (12 * 16) - 1);
        card.Peek(StatusB).Should().Be(0x10);
        Run(card, 1);
        for (int sector = 1; sector < 25; sector++)
        {
            (card.Peek(StatusB) & 0x8F).Should().Be(0x80 | (sector % 10));
            Run(card, NorthStarController.SectorTicks);
        }
    }

    /// <summary>
    ///  Without a hole the card makes its own sector pulses, about every 32 ms, and with a drive that has no disk, whose
    ///  hole signal stays on, about every 16.
    /// </summary>
    [TestMethod]
    public void TheCardMakesSectorsWithoutADisk()
    {
        NorthStarController card = Card();
        ((int)Ticks(card, () => (card.Peek(StatusB) & 0x80) != 0)).Should().Be(((4096 - 4) * 16));
        card.Read(ResetFlag);
        ((int)Ticks(card, () => (card.Peek(StatusB) & 0x80) != 0)).Should().Be(((4096 - 4) * 16));

        card.Read(MotorOn);
        card.Read(0xEB01);
        Ticks(card, () => (card.Peek(StatusA) & 0x40) == 0);
        Ticks(card, () => (card.Peek(StatusA) & 0x40) != 0);
        card.Read(ResetFlag);
        ((int)Ticks(card, () => (card.Peek(StatusA) & 0x80) != 0)).Should().Be(((2048 - 4) * 16));
    }

    /// <summary>
    ///  The motors stop after 16 revolutions without a command that asks for them, which also lets go of the drive, and
    ///  at the reset command.
    /// </summary>
    [TestMethod]
    public void TheMotorsStop()
    {
        NorthStarController card = Card(NorthStarDisk.Blank());
        SelectDrive(card, 1);
        ToSector(card, 0);
        card.Read(MotorOn);
        ulong ticks = Ticks(card, () => !card.MotorOn);
        ticks.Should().Be(16 * 10 * NorthStarController.SectorTicks);
        card.Selected.Should().BeNull();
        card.Read(0xEB01);
        card.Selected.Should().BeNull("the select register is held clear while the motors are off");

        SelectDrive(card, 1);
        card.Selected.Should().BeSameAs(card.Drives[0]);
        card.Read(ResetCard);
        card.MotorOn.Should().BeFalse();
        card.Selected.Should().BeNull();
    }

    /// <summary>
    ///  The head steps as the step flip-flop goes off, in or out by the direction, and stops at the ends.
    /// </summary>
    [TestMethod]
    public void TheHeadSteps()
    {
        NorthStarController card = Card(NorthStarDisk.Blank());
        SelectDrive(card, 1);
        card.Read(0xEB1D);
        card.Read(0xEB09);
        card.Drives[0].Track.Should().Be(0);
        card.Read(0xEB08);
        card.Drives[0].Track.Should().Be(1);
        (card.Peek(StatusA) & 1).Should().Be(0);
        for (int step = 0; step < 40; step++) { Step(card); }
        card.Drives[0].Track.Should().Be(34);
        card.Read(0xEB1C);
        for (int step = 0; step < 40; step++) { Step(card); }
        card.Drives[0].Track.Should().Be(0);
        (card.Peek(StatusA) & 1).Should().Be(1);
        card.Drives[1].Track.Should().Be(0);
    }

    /// <summary>
    ///  A sector reads after the head settles: the body flag at its sync character, the data, and the check character,
    ///  the CPU waiting for each.
    /// </summary>
    [TestMethod]
    public void SectorsRead()
    {
        byte[] image = Image();
        NorthStarController card = Card(NorthStarDisk.Load(image));
        SelectDrive(card, 1);
        Ticks(card, () => (card.Peek(StatusA) & 4) != 0, 150_000).Should().Be(150_000, "the head takes 75 ms to load");
        ToSector(card, 3);
        byte[] sector = ReadSector(card);
        sector[..256].Should().Equal(image[(3 * 256)..(4 * 256)]);
        sector[256].Should().Be(NorthStarDisk.Check(sector.AsSpan(0, 256)));
    }

    /// <summary>
    ///  The check character is each byte exclusive-ORed in and the result cycled left.
    /// </summary>
    [TestMethod]
    public void TheCheckCharacterCycles()
    {
        NorthStarDisk.Check([]).Should().Be(0);
        NorthStarDisk.Check([0x81]).Should().Be(0x03);
        NorthStarDisk.Check([0x81, 0x01]).Should().Be(0x04);
    }

    /// <summary>
    ///  A sector written as the manual's step 5 does is on the disk when the next begins, and reads back.
    /// </summary>
    [TestMethod]
    public void SectorsWrite()
    {
        NorthStarDisk disk = NorthStarDisk.Load(Image());
        NorthStarController card = Card(disk);
        SelectDrive(card, 1);
        Run(card, 200_000);
        ToSector(card, 5);
        byte[] data = [.. Enumerable.Range(0, 256).Select(value => (byte)(255 - value))];
        ulong toFirst = WriteSector(card, data, NorthStarDisk.Check(data));
        toFirst.Should().Be(20 * 16, "a bit after the window, then the rest of the card's own byte of zeros");
        disk.IsDirty.Should().BeTrue("each byte is on the disk as it is written");
        disk.ToImage()[(5 * 256)..(6 * 256)].Should().Equal(data);
        ToSector(card, 5);
        ReadSector(card)[..256].Should().Equal(data);

        // The same data again is no change.
        disk.MarkSaved();
        ToSector(card, 5);
        WriteSector(card, data, NorthStarDisk.Check(data));
        ToSector(card, 6);
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  A wrong check character reads back as it was written, and a good write mends the sector.
    /// </summary>
    [TestMethod]
    public void AWrongCheckCharacterStays()
    {
        NorthStarDisk disk = NorthStarDisk.Blank();
        NorthStarController card = Card(disk);
        SelectDrive(card, 1);
        Run(card, 200_000);
        ToSector(card, 2);
        byte[] data = new byte[256];
        data[0] = 0x42;
        WriteSector(card, data, 0x99);
        ToSector(card, 2);
        ReadSector(card)[256].Should().Be(0x99);
        disk.ToImage()[2 * 256].Should().Be(0x42);
        ToSector(card, 2);
        WriteSector(card, data, NorthStarDisk.Check(data));
        ToSector(card, 2);
        ReadSector(card)[256].Should().Be(NorthStarDisk.Check(data));
    }

    /// <summary>
    ///  Nothing is written on a protected disk, nor when the request comes after the window.
    /// </summary>
    [TestMethod]
    public void WritesNeedTheWindowAndAnUnprotectedDisk()
    {
        NorthStarDisk disk = NorthStarDisk.Blank();
        NorthStarController card = Card(disk);
        SelectDrive(card, 1);
        disk.IsWriteProtected = true;
        ToSector(card, 0);
        (card.Peek(StatusA) & 2).Should().Be(2);
        WriteSector(card, [.. Enumerable.Repeat((byte)1, 256)], 0);
        ToSector(card, 1);
        disk.IsDirty.Should().BeFalse();

        disk.IsWriteProtected = false;
        ToSector(card, 2);
        Run(card, 12 * 16);
        card.Read(StartWrite);
        Run(card, 1000);
        (card.Peek(StatusA) & 8).Should().Be(0);
        ToSector(card, 3);
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  A disk that comes out during a write keeps what was written.
    /// </summary>
    [TestMethod]
    public void AnEjectedDiskKeepsItsWrite()
    {
        NorthStarDisk disk = NorthStarDisk.Blank();
        NorthStarController card = Card(disk);
        SelectDrive(card, 1);
        ToSector(card, 7);
        card.Read(StartWrite);
        for (int zero = 0; zero < 15; zero++) { WriteByte(card, 0); }
        WriteByte(card, NorthStarDisk.Sync);
        for (int count = 0; count < 100; count++) { WriteByte(card, 0x55); }
        card.Drives[0].Media?.Changed.Should().BeTrue("the host asks about a changed disk before it comes out");
        card.Drives[0].Eject().Should().BeSameAs(disk);
        disk.ToImage()[(7 * 256)..(8 * 256)].Count(value => value == 0x55).Should().Be(100);
    }

    /// <summary>
    ///  The card's 2 MHz clock keeps its time on a faster CPU, as the Sol-20's.
    /// </summary>
    [TestMethod]
    public void TheClockIsTheCardsOwn()
    {
        const int CpuHertz = 2_045_455;
        NorthStarController card = new(Prom(), CpuHertz);
        Run(card, CpuHertz);
        card.Clock.Should().Be(NorthStarController.ClockHertz);
    }

    /// <summary>
    ///  Images are the single density disk's size, and the double density ones are refused by name.
    /// </summary>
    [TestMethod]
    public void ImagesAreTheDisksSize()
    {
        byte[] image = Image();
        (NorthStarDisk disk, NorthStarDiskCodec codec) = NorthStarDiskCodec.Load(image);
        codec.Encode(disk.Snapshot()).Bytes.Should().Equal(image);
        Action dual = () => NorthStarDisk.Load(new byte[179_200]);
        dual.Should().Throw<InvalidDataException>().WithMessage("*double density*");
        Action other = () => NorthStarDisk.Load(new byte[100]);
        other.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  On an Altair the card answers in place of RAM, looking at it changes nothing, and a program's read waits for a
    ///  byte: the instruction steps whole.
    /// </summary>
    [TestMethod]
    public void TheAltairWaitsForTheCard()
    {
        AltairMachine machine = Altair();
        AltairBus bus = machine.Bus;
        bus.Area(0xE900).Should().Be(AltairMemoryArea.CardRom);
        bus.Area(0xEB00).Should().Be(AltairMemoryArea.CardIo);
        bus.Area(0xEC00).Should().Be(AltairMemoryArea.Ram);
        bus.Write(0xE900, 0x55);
        bus.Peek(0xE900).Should().Be(0);

        // LDA $EB90 starts the motors only when it runs; LDA $EB50 waits for a byte, and
        // the NOPs let the bit go by in which it would not.
        bus.Peek(MotorOn);
        NorthStarController card = Fitted(machine);
        card.MotorOn.Should().BeFalse();
        Load(machine, 0x3A, 0x90, 0xEB, 0x3A, 0x50, 0xEB, 0, 0, 0x3A, 0x50, 0xEB);
        machine.StepInstruction().Cycles.Should().Be(13);
        card.MotorOn.Should().BeTrue();
        for (int instruction = 0; instruction < 3; instruction++) { machine.StepInstruction(); }
        ProcessorExecutionResult read = machine.StepInstruction();
        read.Stop.Should().NotBe(StepStop.BudgetExhausted);
        read.Cycles.Should().Be(128 - 8, "a byte takes 64 microseconds, and the NOPs 4");
        machine.Processor.Registers.PC.Should().Be(11);
    }

    /// <summary>
    ///  The front panel stops, steps and starts a program that waits for the card.
    /// </summary>
    [TestMethod]
    public void TheFrontPanelStepsThroughTheCardsWaits()
    {
        AltairMachine machine = Altair();

        // Reads a byte over and over.
        Load(machine, 0x3A, 0x50, 0xEB, 0x23, 0xC3, 0x00, 0x00);
        machine.Run(1000);
        machine.FrontPanel.Stop();
        machine.Run(1000);
        machine.FrontPanel.Running.Should().BeFalse();
        ushort counted = machine.Processor.Registers.HL;
        ushort at = machine.Processor.AddressBus;
        machine.Run(5000);
        machine.Processor.AddressBus.Should().Be(at);

        // The loop is 4 machine cycles of the LDA, one of the INX and 3 of the JMP.
        HashSet<ushort> seen = [];
        for (int cycle = 0; cycle < 8; cycle++)
        {
            machine.FrontPanel.SingleStep();
            machine.Run(1000);
            seen.Add(machine.Processor.AddressBus);
            machine.Processor.IsHeld.Should().BeTrue();
        }

        seen.Should().BeEquivalentTo(new ushort[] { 0, 1, 2, ReadByte, 3, 4, 5, 6 });
        machine.Processor.AddressBus.Should().Be(at);
        machine.Processor.Registers.HL.Should().Be((ushort)(counted + 1));
        machine.FrontPanel.Run();
        machine.Run(1000);
        machine.Processor.Registers.HL.Should().BeGreaterThan((ushort)(counted + 3));
    }

    /// <summary>
    ///  A launch fits the card when diskController names it or its first disk is an .nsi image, and refuses what does
    ///  not go together.
    /// </summary>
    [TestMethod]
    public void LaunchesFitTheCard()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-north-star-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string disk = Path.Join(folder, "work.nsi");
            File.WriteAllBytes(disk, Image());
            JsonObject args = Args($$"""{ "disks": [null, {{Json(disk)}}], "romDirectory": {{Json(folder)}} }""");
            Refuses(args, "*mds-a-boot.bin*");
            File.WriteAllBytes(Path.Join(folder, AltairDebugTarget.NorthStarDump), Prom());

            AltairDebugTarget target = AltairDebugTarget.Launch(args);
            target.ProgramCounter.Should().Be(NorthStarController.BootAddress);
            target.Drives.Should().BeEmpty("the 88-DCDD is not fitted");
            IEnumerable<string> drives = target.InstalledDevices.OfType<IDiskDrive>().Select(device => device.Id);
            drives.Should().Equal("northStar1", "northStar2", "northStar3");
            IDevice second = target.InstalledDevices.Single(device => device.Id == "northStar2");
            second.Media.Should().NotBeNull();
            target.Hardware().Should().Contain(row => row.Name == "North Star MDS-A");

            // Reading a full drive is I/O, and the PROM's wait for a disk in an empty one is not.
            NorthStarController card = Fitted(target.Machine);
            SelectDrive(card, 2);
            target.ActiveDisk.Should().BeSameAs(second);
            card.Read(0xEB01);
            target.ActiveDisk.Should().BeNull();

            // A change saves back to the image.
            NorthStarDisk medium = Medium((NorthStarDrive)second);
            byte[] recording = new byte[NorthStarDisk.RecordedBytes];
            medium.ReadRecording(4, 2, recording);
            recording[16] ^= 0xFF;
            recording[16 + 256] = NorthStarDisk.Check(recording.AsSpan(16, 256));
            medium.WriteRecording(4, 2, recording);
            target.Requests["retro/media"](Args("""{ "action": "save", "device": "northStar2" }"""));
            File.ReadAllBytes(disk)[42 * 256].Should().Be((byte)(Image()[42 * 256] ^ 0xFF));

            args = Args($$"""{ "diskController": "northStar", "romDirectory": {{Json(folder)}} }""");
            Fitted(AltairDebugTarget.Launch(args).Machine).Drives.Should().HaveCount(3);

            // A tape does not choose MBL over the controller's PROM, but startProm does.
            string tape = Path.Join(folder, "basic.tap");
            File.WriteAllBytes(tape, [0xC2]);
            args["cassette"] = tape;
            AltairDebugTarget.Launch(args).ProgramCounter.Should().Be(NorthStarController.BootAddress);
            AltairDebugTarget.Launch(args, loads: true).ProgramCounter.Should().Be(0, "a program starts in its place");
            args["startProm"] = "mbl";
            args["roms"] = "sdk";
            AltairDebugTarget.Launch(args).ProgramCounter.Should().Be(AltairBus.MblAddress);

            Refuses(Args("""{ "diskController": "tarbell" }"""), "diskController must be*");
            Refuses(Args($$"""{ "diskController": false, "disks": [{{Json(disk)}}] }"""), "Disks need*");
            Refuses(
                Args($$"""{ "disks": [{{Json(disk)}}, null, null, null], "romDirectory": {{Json(folder)}} }"""),
                "The North Star controller has 3 drives.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch whose image is gone keeps the controller that its disks brought, so the disk kept from the last run has
    ///  its drive.
    /// </summary>
    [TestMethod]
    public void AGoneImageKeepsItsController()
    {
        string gone = Path.Join(Path.GetTempPath(), $"retrocore-gone-{Guid.NewGuid():N}");
        Without($"{gone}.nsi", "/disks/cpm.dsk").Should().Be("\"northStar\"");
        Without($"{gone}.dsk", "/disks/dos.nsi").Should().Be("true");

        static string? Without(string image, string other)
        {
            JsonObject launch = new() { ["machine"] = "altair", ["disks"] = new JsonArray(image, other) };
            JsonObject without = OffMachine.WithoutGoneImages(launch, [image], []);
            (without["disks"] as JsonArray)?[0].Should().BeNull();
            launch["diskController"].Should().BeNull();
            return without["diskController"]?.ToJsonString();
        }
    }

    /// <summary>
    ///  North Star DOS 5.1 boots from the PROM, lists its disk and runs BASIC, which saves a program and loads it back.
    /// </summary>
    [TestMethod]
    public void NorthStarDosAndBasicRun()
    {
        AltairMachine machine = Boot("ns-dos-5.1-sd.nsi");
        Expect(machine, "*", 10);
        Type(machine, "LI\r");
        string listing = Expect(machine, "BASIC", 10);
        listing.Should().Contain("DOS");
        Settle(machine);
        Type(machine, "GO BASIC\r");
        Expect(machine, "READY", 20);
        Type(machine, "10 PRINT \"SUM\",6*7\r");
        Type(machine, "RUN\r");
        Expect(machine, "SUM 42", 10);
        NorthStarDisk disk = Medium(Fitted(machine).Drives[0]);
        disk.IsDirty.Should().BeFalse();
        Type(machine, "NSAVE ADDER\r");
        Settle(machine);
        disk.IsDirty.Should().BeTrue(Screen(machine));

        // Another machine loads it from the image.
        AltairMachine second = Boot(NorthStarDisk.Load(disk.ToImage()));
        Expect(second, "*", 10);
        Type(second, "GO BASIC\r");
        Expect(second, "READY", 20);
        Type(second, "LOAD ADDER\r");
        Settle(second);
        Type(second, "RUN\r");
        Expect(second, "SUM 42", 10);
    }

    /// <summary>
    ///  CP/M 2.2 for the card boots, lists its disk, and renames a file, which changes the disk.
    /// </summary>
    [TestMethod]
    public void CpmRuns()
    {
        AltairMachine machine = Boot("ns-cpm22b-48k-sd.nsi");
        Expect(machine, "A>", 20);
        Type(machine, "DIR\r");
        Expect(machine, "PIP", 20).Should().Contain("COM");
        Settle(machine);
        NorthStarDisk disk = Medium(Fitted(machine).Drives[0]);
        disk.IsDirty.Should().BeFalse();
        Type(machine, "REN QQ.COM=PIP.COM\r");
        Settle(machine);
        Type(machine, "DIR QQ.*\r");
        Expect(machine, "QQ       COM", 20);
        disk.IsDirty.Should().BeTrue(Screen(machine));
    }

    private static string Json(string path) => JsonSerializer.Serialize(path);

    private static JsonObject Args(string json) => JsonNode.Parse(json) as JsonObject ?? throw new FormatException(json);

    private static void Refuses(JsonObject args, string message)
    {
        Action launch = () => AltairDebugTarget.Launch((JsonObject)args.DeepClone());
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    private static byte[] Prom() => [.. Enumerable.Range(0, 256).Select(value => (byte)value)];

    private static byte[] Image()
    {
        byte[] image = new byte[NorthStarDisk.ImageBytes];
        new Random(1977).NextBytes(image);
        return image;
    }

    private static NorthStarController Card(NorthStarDisk? disk = null)
    {
        NorthStarController card = new(Prom(), NorthStarController.ClockHertz);
        if (disk is not null) { card.Drives[0].Insert(disk, "disk.nsi", NorthStarDiskCodec.Name); }
        return card;
    }

    private static void Run(NorthStarController card, int cycles, ushort address = Idle)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { card.Tick(address, reading: address != Idle); }
    }

    private static ulong Ticks(NorthStarController card, Func<bool> until, int most = 10_000_000)
    {
        ulong start = card.Clock;
        for (int cycle = 0; cycle < most && !until(); cycle++) { Run(card, 1); }
        return card.Clock - start;
    }

    private static void SelectDrive(NorthStarController card, int number)
    {
        card.Read(MotorOn);
        card.Read((ushort)(0xEB00 | number));
    }

    private static void Step(NorthStarController card)
    {
        card.Read(0xEB09);
        card.Read(0xEB08);
    }

    // Runs to the start of a sector, by its number on the disk, after a whole revolution so the count is right.
    private static void ToSector(NorthStarController card, int sector)
    {
        Run(card, NorthStarController.SectorTicks * 11);
        card.Read(MotorOn);
        for (int most = 0; card.Peek(StatusB) != (0xD0 | sector) && most < 1_000_000; most++) { Run(card, 1); }
        card.Peek(StatusB).Should().Be((byte)(0xD0 | sector));
    }

    // A read or write as the CPU makes it: the address stays out until the card lets go.
    private static byte Access(NorthStarController card, ushort address)
    {
        do
        {
            Run(card, 1, address);
        }
        while (card.Holds);

        return card.Read(address);
    }

    private static void WriteByte(NorthStarController card, byte value)
    {
        Access(card, (ushort)(0xEA00 | value));
        Run(card, 20);
    }

    private static byte[] ReadSector(NorthStarController card)
    {
        Ticks(card, () => (card.Peek(StatusA) & 4) != 0, 4000).Should().BeLessThan(4000, "the sync character comes");
        byte[] bytes = new byte[257];
        for (int index = 0; index < bytes.Length; index++)
        {
            bytes[index] = Access(card, ReadByte);
            Run(card, 20);
        }

        return bytes;
    }

    // Returns the ticks from the sector's start until the first byte was taken.
    private static ulong WriteSector(NorthStarController card, byte[] data, byte check)
    {
        ulong start = card.Clock;
        card.Read(StartWrite);
        Ticks(card, () => (card.Peek(StatusA) & 8) != 0, 13 * 16);
        Access(card, 0xEA00);
        ulong first = card.Clock - start;
        Run(card, 20);
        for (int zero = 1; zero < 15; zero++) { WriteByte(card, 0); }
        WriteByte(card, NorthStarDisk.Sync);
        foreach (byte value in data) { WriteByte(card, value); }
        WriteByte(card, check);
        return first;
    }

    private static NorthStarController Fitted(AltairMachine machine) =>
        machine.Bus.Card as NorthStarController ?? throw new InvalidOperationException("The card is not fitted.");

    private static NorthStarDisk Medium(NorthStarDrive drive) =>
        drive.Disk ?? throw new InvalidOperationException("The drive is empty.");

    private static AltairMachine Altair() => new(new(), roms: null, Card());

    private static void Load(AltairMachine machine, params ReadOnlySpan<byte> program)
    {
        for (int index = 0; index < program.Length; index++) { machine.Bus.Write((ushort)index, program[index]); }
    }

    private static AltairMachine Boot(string name) => Boot(NorthStarDisk.Load(Fixture(name)));

    private static AltairMachine Boot(NorthStarDisk disk)
    {
        NorthStarController card = new(AltairSdkModules.AssembleNorthStar().Sections[0].Bytes.Span, AltairTiming.ClockHertz);
        card.Drives[0].Insert(disk, "disk.nsi", NorthStarDiskCodec.Name);
        AltairMachine machine = new(new() { RamKilobytes = 56 }, roms: null, card);
        machine.Processor.Registers = machine.Processor.Registers with { PC = NorthStarController.BootAddress };
        return machine;
    }

    private static byte[] Fixture(string name)
    {
        string path = Path.Join(External, name);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_ALTAIR_DISK to the Altair disk files ({name}).");
        }

        return File.ReadAllBytes(path);
    }

    private static string Screen(AltairMachine machine) =>
        string.Join('\n', Enumerable.Range(0, AltairTerminal.Rows).Select(machine.Terminal.Line)).TrimEnd();

    private static string Expect(AltairMachine machine, string text, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10 && !Screen(machine).Contains(text, StringComparison.Ordinal); tenth++)
        {
            machine.Run(AltairTiming.ClockHertz / 10);
        }

        string screen = Screen(machine);
        screen.Should().Contain(text);
        return screen;
    }

    private static void Settle(AltairMachine machine) => machine.Run(AltairTiming.ClockHertz * 20);

    private static void Type(AltairMachine machine, string text)
    {
        foreach (char key in text)
        {
            machine.Terminal.Type((byte)key);
            machine.Run(AltairTiming.ClockHertz / 5);
        }
    }
}
