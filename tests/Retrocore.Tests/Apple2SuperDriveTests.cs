// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The 3.5 controller as hardware: Apple's firmware, built from the SDK's source, on the card's own processor.
/// </summary>
[TestClass]
public sealed class Apple2SuperDriveTests
{
    private const int Slot = 5;
    private const ushort Caller = 0x2000;
    private const ushort List = 0x2100;
    private const ushort Buffer = 0x3000;
    private const byte Low = Buffer & 0xFF;
    private const byte High = Buffer >> 8;

    // The card's self-test is about a quarter of a second, and its search for drives and bus devices follows.
    private const int StartLimit = 100_000_000;
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static readonly Lazy<byte[]> s_firmware = new(Assemble);

    /// <summary>
    ///  The card's self-test passes: the slot page has the SmartPort signature, its waits are released and the light is
    ///  out. Until then the host's calls wait on themselves.
    /// </summary>
    [TestMethod]
    public void SelfTestPassesAndReleasesTheHost()
    {
        Apple2Machine machine = Machine();
        Apple2SuperDriveCard card = Card(machine);
        machine.Bus.Peek(0xC522).Should().Be(0xFE, "a call waits on itself");
        card.IsLit.Should().BeTrue("the self-test is running");

        Start(machine);
        byte[] signature = [.. Enumerable.Range(0, 8).Select(i => machine.Bus.Peek((ushort)(0xC500 + i)))];
        signature.Should().Equal(0xA2, 0x20, 0xA2, 0x00, 0xA0, 0x03, 0xA9, 0x00);
        machine.Bus.Peek(0xC50C).Should().Be(0x16, "a boot goes on to the call");
        machine.Bus.Peek(0xC522).Should().Be(0x00, "a call falls through");
        card.IsLit.Should().BeFalse();
    }

    /// <summary>
    ///  A STATUS of unit 0 goes from the host through Apple's firmware to the card's processor and back: its two
    ///  drives, and the controller's name.
    /// </summary>
    [TestMethod]
    public void AnswersStatusThroughApplesFirmware()
    {
        Apple2Machine machine = Machine();
        SmartPort(machine, command: 0, [3, 0, Buffer & 0xFF, Buffer >> 8, 0]).Accumulator.Should().Be(0);
        machine.Bus.Peek(Buffer).Should().Be(2, "both drives are found");

        ProcessorRegisters name = SmartPort(machine, command: 0, [3, 0, Buffer & 0xFF, Buffer >> 8, 1]);
        name.Accumulator.Should().Be(0);
        (name.X | (name.Y << 8)).Should().Be(31);
        new string([.. Enumerable.Range(1, 30).Select(i => (char)(machine.Bus.Peek((ushort)(Buffer + i)) & 0x7F))])
            .Should().Be("APPLE UNIVERSAL 3.5 CONTROLLER");

        Block(machine, command: 1, block: 0).Should().Be(0x2F, "drive 1 is empty");
        SmartPort(machine, command: 1, [3, 3, Buffer & 0xFF, Buffer >> 8, 0, 0, 0]).Accumulator
            .Should().Be(0x11, "there is no unit 3");
    }

    /// <summary>
    ///  Apple's firmware finds each kind of disk, answers its size, reads blocks from its start, middle and end, and
    ///  writes one that goes in the disk.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr400)]
    [DataRow(Disk35Format.Gcr800)]
    [DataRow(Disk35Format.Mfm720)]
    [DataRow(Disk35Format.Mfm1440)]
    public void ReadsAndWritesEachKindOfDisk(Disk35Format format)
    {
        Apple2Machine machine = Machine();
        Disk35Disk disk = Patterned(format);
        Card(machine).GetDrive(drive: 1).Insert(disk);
        SmartPort(machine, command: 0, [3, 1, Buffer & 0xFF, Buffer >> 8, 0]).Accumulator.Should().Be(0);
        int size = machine.Bus.Peek(Buffer + 1) | (machine.Bus.Peek(Buffer + 2) << 8);
        size.Should().Be(Disk35Disk.BlocksOf(format));

        byte[] expected = new byte[512];
        foreach (int block in (int[])[0, 1, (size / 2) + 3, size - 1])
        {
            Block(machine, command: 1, block).Should().Be(0, $"block {block} is read");
            disk.ReadBlock((uint)block, expected);
            Memory(machine).Should().Equal(expected, $"block {block}");
        }

        byte[] written = [.. Enumerable.Range(0, 512).Select(i => (byte)(i * 7))];
        Poke(machine, Buffer, written);
        Block(machine, command: 2, size - 5).Should().Be(0);
        Card(machine).GetDrive(drive: 1).Disk.Should().BeSameAs(disk);
        disk.ReadBlock((uint)(size - 5), expected);
        expected.Should().Equal(written);
    }

    /// <summary>
    ///  FORMAT writes every track of each kind of disk, whose blocks are then zeros that read without an error. SETFORMAT
    ///  chooses the kinds that are not the disk's default.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="kind">The number SETFORMAT takes for it, or 0 for the default.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr400, 0x02)]
    [DataRow(Disk35Format.Gcr800, 0)]
    [DataRow(Disk35Format.Mfm720, 0x08)]
    [DataRow(Disk35Format.Mfm1440, 0)]
    public void FormatsEachKindOfDisk(Disk35Format format, int kind)
    {
        Apple2Machine machine = Machine();
        Disk35Disk disk = Patterned(format);
        Card(machine).GetDrive(drive: 2).Insert(disk);
        if (kind != 0)
        {
            Poke(machine, Buffer, [(byte)kind]);
            SmartPort(machine, command: 0x0A, [3, 2, Buffer & 0xFF, Buffer >> 8, 1]).Accumulator.Should().Be(0);
        }

        SmartPort(machine, command: 3, [1, 2]).Accumulator.Should().Be(0);
        Card(machine).GetDrive(drive: 2).Disk.Should().BeSameAs(disk);
        disk.ToImage().Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  An eject takes the disk out, and the next call finds the drive empty.
    /// </summary>
    [TestMethod]
    public void EjectsTheDisk()
    {
        Apple2Machine machine = Machine();
        Disk35Disk disk = Patterned(Disk35Format.Gcr800);
        Card(machine).GetDrive(drive: 1).Insert(disk);
        Block(machine, command: 1, block: 2).Should().Be(0);
        Poke(machine, Buffer, [0, 0]);
        SmartPort(machine, command: 4, [3, 1, Buffer & 0xFF, Buffer >> 8, 4]).Accumulator.Should().Be(0);
        Card(machine).GetDrive(drive: 1).Disk.Should().BeNull();
        Card(machine).GetDrive(drive: 1).Ejected.Should().BeSameAs(disk);
        Block(machine, command: 1, block: 2).Should().Be(0x2F);
    }

    /// <summary>
    ///  A write to a locked disk is refused, and the disk is as it was.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr800)]
    [DataRow(Disk35Format.Mfm1440)]
    public void RefusesToWriteALockedDisk(Disk35Format format)
    {
        Apple2Machine machine = Machine();
        Disk35Disk disk = Patterned(format);
        byte[] before = disk.ToImage();
        disk.IsWriteProtected = true;
        Card(machine).GetDrive(drive: 1).Insert(disk);
        Block(machine, command: 2, block: 7).Should().Be(0x2B);
        SmartPort(machine, command: 3, [1, 1]).Accumulator.Should().Be(0x2B);
        Card(machine).GetDrive(drive: 1).Disk.Should().BeSameAs(disk);
        disk.ToImage().Should().Equal(before);
    }

    /// <summary>
    ///  A reset of the host runs the card's self-test again, and the card answers after it.
    /// </summary>
    [TestMethod]
    public void HostResetRestartsTheCard()
    {
        Apple2Machine machine = Machine();
        Start(machine);
        machine.Reset();
        machine.Run(cycles: 2_000);
        machine.Bus.Peek(0xC522).Should().Be(0xFE, "the self-test put the wait back");
        SmartPort(machine, command: 0, [3, 0, Buffer & 0xFF, Buffer >> 8, 0]).Accumulator.Should().Be(0);
    }

    /// <summary>
    ///  The card answers at $C800 from an access to its $Cn page until one to $CFFF, showing the bank of its RAM that an
    ///  access to its ports chose, and always the same RAM at $CC00.
    /// </summary>
    [TestMethod]
    public void TheWindowShowsTheBankChosen()
    {
        Apple2Machine machine = Machine();
        Apple2Bus bus = machine.Bus;
        Apple2SuperDriveCard card = Card(machine);
        bus.Peek(0xC800).Should().Be(0xFF, "the card has not taken $C800");
        bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
        bus.Peek(0xC500);
        bus.Peek(0xC800).Should().Be(0xFF, "a debugger's read takes nothing");

        bus.Read(0xC500);
        bus.Read(0xC0DF);
        bus.Write(0xC812, 0x5A);
        card.Ram[0x3C12].Should().Be(0x5A);
        bus.Write(0xC0D3, 0);
        bus.Peek(0xC812).Should().Be(0);
        bus.ReadArea(0xC812).Should().Be(Apple2MemoryArea.CardRam);
        bus.WriteArea(0xC812).Should().Be(Apple2MemoryArea.CardRam);
        bus.Write(0xCA01, 0xA5);
        card.Ram[0x0E01].Should().Be(0xA5);
        bus.Write(0xCFFE, 0x77);
        card.Ram[0x7FFE].Should().Be(0x77);

        bus.Read(0xCFFF);
        bus.Peek(0xCFFE).Should().Be(0xFF, "released");
        byte before = card.Ram[0x7B20];
        bus.Write(0xC520, (byte)~before);
        card.Ram[0x7B20].Should().Be(before, "the slot page is read only");
        bus.Peek(0xCFFE).Should().Be(0x77, "the write took $C800");
        bus.Write(0xCFFF, 0x66);
        bus.Peek(0xCFFE).Should().Be(0xFF);
        card.Ram[0x7FFF].Should().Be(0x66, "the access that releases it still reaches it");
    }

    /// <summary>
    ///  The IIe's own firmware at $C800 keeps the card's RAM off the bus.
    /// </summary>
    [TestMethod]
    public void TheInternalRomComesFirst()
    {
        Apple2Bus bus = Machine().Bus;
        bus.Read(0xC500);
        bus.Read(0xC300);
        bus.Peek(0xC800).Should().Be(bus.Roms.System[0x800]);
        bus.Read(0xCFFF);
        bus.Peek(0xC800).Should().Be(0xFF, "$CFFF released the card too");
        bus.Write(0xC007, 0);
        bus.Peek(0xC500).Should().Be(bus.Roms.System[0x500]);
    }

    /// <summary>
    ///  One such card goes in a free slot, and comes out.
    /// </summary>
    [TestMethod]
    public void OneCardTakesAFreeSlot()
    {
        Apple2Bus bus = Machine().Bus;
        bus.IsSlotFree(Slot).Should().BeFalse();
        ((Action)(() => bus.InstallSuperDrive(2, s_firmware.Value))).Should().Throw<InvalidOperationException>();
        ((Action)(() => bus.InstallDisk35(Slot))).Should().Throw<InvalidOperationException>();
        bus.RemoveSuperDrive();
        bus.IsSlotFree(Slot).Should().BeTrue();
        bus.Peek(0xC500).Should().Be(0xFF);
        ((Action)(() => bus.InstallSuperDrive(Slot, new byte[256]))).Should().Throw<ArgumentException>();
        bus.SuperDrive.Should().BeNull();
    }

    /// <summary>
    ///  Apple's firmware reads a disk put in place of one of another kind, taken out by hand just after a call, while the
    ///  drive may still turn: at once, or after a while with the drive empty.
    /// </summary>
    /// <param name="first">The disk taken out.</param>
    /// <param name="second">The disk put in.</param>
    /// <param name="wait">Whether the drive stays empty for a while, and the host waits before it reads.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr400, Disk35Format.Mfm1440, false)]
    [DataRow(Disk35Format.Mfm1440, Disk35Format.Gcr400, false)]
    [DataRow(Disk35Format.Gcr800, Disk35Format.Mfm1440, true)]
    [DataRow(Disk35Format.Mfm1440, Disk35Format.Gcr800, true)]
    public void ADiskOfAnotherKindCanReplaceOne(Disk35Format first, Disk35Format second, bool wait)
    {
        Apple2Machine machine = Machine();
        SonyDrive drive = Card(machine).GetDrive(1);
        Disk35Disk replacement = Patterned(second);
        drive.Insert(Patterned(first));
        Block(machine, 1, block: 5).Should().Be(0);
        if (wait)
        {
            drive.Eject();
            Wait(machine);
        }

        drive.Insert(replacement);
        if (wait) { Wait(machine); }
        Block(machine, 1, block: 6).Should().Be(0);
        byte[] block = new byte[512];
        replacement.ReadBlock(6, block);
        Memory(machine).Should().Equal(block);
    }

    /// <summary>
    ///  A program sees the compatible card and Apple's firmware answer SmartPort's and ProDOS's calls the same: the
    ///  error, the carry, X and Y when there is no error, and the caller's buffer. The calls they answer differently are
    ///  listed, with both answers.
    /// </summary>
    [TestMethod]
    public void BothCardsAnswerCallsAlike()
    {
        Apple2Machine hardware = Machine();
        Apple2Machine simple = new(Apple2Model.IIeEnhanced, s_roms.Value);
        simple.Run(cycles: 7);
        simple.Bus.InstallDisk35(Slot);
        Dictionary<string, (string Simple, string Firmware)> differences = [];

        // With no disk; then the calls that take an extended call's changed disk.
        CallsWithoutADisk();
        Insert(0, Disk35Format.Gcr800, isReadOnly: false);
        Compare("extended read of a new disk", 0x41, [3, 1, Low, High, 0, 0, 0x3F, 6, 0, 0]);
        Compare("extended read", 0x41, [3, 1, Low, High, 0, 0, 0x3F, 6, 0, 0]);
        Insert(0, Disk35Format.Gcr800, isReadOnly: false);
        Compare("extended status of a new disk", 0x40, [3, 1, Low, High, 0, 0, 0]);
        Compare("extended read after status", 0x41, [3, 1, Low, High, 0, 0, 0x3F, 6, 0, 0]);
        Insert(0, Disk35Format.Gcr800, isReadOnly: false);
        Compare("status of a new disk", 0, [3, 1, Low, High, 0]);
        Compare("extended read after a standard status", 0x41, [3, 1, Low, High, 0, 0, 0x3F, 6, 0, 0]);

        for (int unit = 0; unit < 4; unit++)
        {
            for (int code = 0; code < 8; code++)
            {
                Compare($"status {unit} {code}", 0, [3, unit, Low, High, code]);
            }
        }

        for (int unit = 0; unit < 4; unit++)
        {
            // Without 4, which ejects, and $11 and $12, which load and run code in the card.
            foreach (int code in (ReadOnlySpan<int>)[0, 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 19, 20])
            {
                Compare($"control {unit} {code:X}", 4, [3, unit, Low, High, code]);
            }

            // The address of the buffer the list itself is in.
            Compare($"set address {unit}", 4, [3, unit, Low, High, 0x10], [2, 0, 0x00, 0x0C]);
            Compare($"peek {unit}", 4, [3, unit, Low, High, 0x13], [2, 0, 0x00, 0x0C]);
        }

        for (int kind = 0; kind < 15; kind++)
        {
            Compare($"set format {kind:X}", 0x0A, [3, 1, Low, High, 1], [(byte)kind]);
        }

        Compare("set format interleave", 0x0A, [3, 1, Low, High, 3], [4, 0, 0x0C]);
        Compare("set format bad interleave", 0x0A, [3, 1, Low, High, 3], [4, 0, 0x0D]);
        Compare("format options", 0x0B, [3, 1, Low, High, 0, 2]);
        Compare("format options of unit 3", 0x0B, [3, 3, Low, High, 0, 2]);
        Compare("read block", 1, [3, 1, Low, High, 0x23, 1, 0]);
        Compare("write block", 2, [3, 1, Low, High, 0x23, 1, 0], [1, 2, 3]);
        Compare("read block back", 1, [3, 1, Low, High, 0x23, 1, 0]);
        Compare("block 0 of unit 3", 1, [3, 3, Low, High, 0, 0, 0]);
        Compare("bad count", 1, [2, 1, Low, High, 0, 0, 0]);
        foreach (int unit in (ReadOnlySpan<int>)[0, 1, 3])
        {
            Compare($"open {unit}", 6, [1, unit]);
            Compare($"close {unit}", 7, [1, unit]);
            Compare($"set format of unit {unit}", 0x0A, [3, unit, Low, High, 1], [2]);
        }

        // The tagged calls look for a disk before they look at the count.
        Compare("tagged write of unit 3, bad count", 9, [4, 3, Low, High, 0, 2, 0, 0, 0]);
        Compare("tagged write of no disk, bad count", 9, [4, 2, Low, High, 0, 2, 0, 0, 0]);
        foreach (int unit in (ReadOnlySpan<int>)[0x80, 0x81, 0x82, 0x83])
        {
            Compare($"extended status {unit:X2}", 0x40, [3, unit, Low, High, 0, 0, 0]);
            Compare($"extended information {unit:X2}", 0x40, [3, unit, Low, High, 0, 0, 3]);
        }

        Compare("command 0C", 0x0C, [1, 0]);
        Compare("past the end", 1, [3, 1, Low, High, 0x40, 6, 0]);
        Compare("block 65536", 1, [3, 1, Low, High, 0, 0, 1]);

        foreach (int unit in (ReadOnlySpan<int>)[0x50, 0xD0, 0x20, 0xA0, 0x00, 0x80])
        {
            for (int command = 0; command < 5; command++)
            {
                if (command != 3) { ComparePro($"ProDOS {command} {unit:X2}", command, unit); }
            }
        }

        Insert(1, Disk35Format.Mfm1440, isReadOnly: true);
        Compare("status of a locked disk", 0, [3, 2, Low, High, 0]);
        Compare("information of a locked disk", 0, [3, 2, Low, High, 3]);
        Compare("write a locked disk", 2, [3, 2, Low, High, 0, 0, 0]);
        Compare("format a locked disk", 3, [1, 2]);
        ComparePro("ProDOS status, locked", 0, 0xD0);
        ComparePro("ProDOS read, locked", 1, 0xD0);
        ComparePro("ProDOS write, locked", 2, 0xD0);
        Compare("write past the end of a locked disk", 2, [3, 2, Low, High, 0x40, 0x0B, 0]);
        Compare("long control list", 4, [3, 1, Low, High, 9], [0, 4]);
        Compare("long control list, bad code", 4, [3, 1, Low, High, 1], [0, 4]);
        Compare("long control list, bad unit", 4, [3, 3, Low, High, 9], [0, 4]);
        Compare("eject", 4, [3, 2, Low, High, 4]);
        Compare("extended read after eject", 0x41, [3, 2, Low, High, 0, 0, 0, 0, 0, 0]);
        Compare("extended read again", 0x41, [3, 2, Low, High, 0, 0, 0, 0, 0, 0]);
        Insert(1, Disk35Format.Mfm720, isReadOnly: false);
        Compare("eject a new disk", 4, [3, 2, Low, High, 4]);
        Compare("extended status after eject", 0x40, [3, 2, Low, High, 0, 0, 0]);
        Compare("extended status again", 0x40, [3, 2, Low, High, 0, 0, 0]);
        Compare("eject again", 4, [3, 2, Low, High, 4]);
        Compare("status after eject", 0, [3, 2, Low, High, 0]);

        // INIT looks at the disks, so none is new to the calls after it.
        Insert(1, Disk35Format.Gcr400, isReadOnly: false);
        Compare("init of unit 3", 5, [1, 3]);
        Compare("init", 5, [1, 0]);
        Compare("extended status after init", 0x40, [3, 2, Low, High, 0, 0, 0]);
        ComparePro("ProDOS format, unit 0", 3, 0x00);

        // Tagged blocks, in drive 1, as Apple's firmware checks that drive's kind of disk even for drive 2, and on a disk
        // that was read, as the firmware's first look at one leaves it reading the wrong byte for its kind. The write is
        // through the lower half of the window, where it runs over none of the host's code.
        Insert(0, Disk35Format.Mfm1440, isReadOnly: false);
        Compare("init for the high-density disk", 5, [1, 0]);
        Compare("tagged write of a high-density disk, bad count", 9, [4, 1, Low, High, 0, 2, 0, 0, 0]);
        Insert(0, Disk35Format.Gcr400, isReadOnly: false);
        Compare("read of a new disk to tag", 1, [3, 1, Low, High, 5, 0, 0]);
        Compare("x tagged write, bad count", 0x49, [4, 1, Low, High, 0, 0, 0, 2, 0, 0, 0, 0]);
        Compare("tagged write, bad count", 9, [4, 1, Low, High, 0, 2, 0, 0, 0]);
        Compare("tagged write past the end", 9, [4, 1, Low, High, 0x0C, 2, 0x20, 3, 0]);
        Compare("tagged write", 9, [4, 1, Low, High, 0x0C, 2, 0, 0, 0], [1, 2, 3]);

        // ProDOS's STATUS of unit 0 is an error that leaves something in Y.
        foreach (Apple2Machine machine in (Apple2Machine[])[simple, hardware])
        {
            ProcessorRegisters status = ProDOS(machine, command: 0, unit: 0);
            (status.Accumulator, status.X, status.Y).Should().Be(((byte)0x2F, (byte)0, (byte)1));
        }

        // Status 5's details of the last call, FORMATOPTIONS, and the block number's third byte, which Apple's firmware
        // leaves out.
        differences.Keys.Should().BeEquivalentTo(
            "status 1 5",
            "status 2 5",
            "format options",
            "block 65536");

        differences["status 1 5"].Simple.Should().Be("00 0008");
        differences["status 1 5"].Firmware.Should().StartWith("00 0008 ");
        differences["format options"].Simple.Should().Be("21");
        differences["format options"].Firmware.Should().StartWith("00 0058 0500", "it lists five kinds");
        differences["block 65536"].Simple.Should().Be("2D");
        differences["block 65536"].Firmware.Should().StartWith("00 0200 ");

        void CallsWithoutADisk()
        {
            Compare("status of no disk", 0, [3, 1, Low, High, 0]);
            Compare("extended information of no disk", 0x40, [3, 1, Low, High, 0, 0, 3]);
            Compare("read no disk", 1, [3, 1, Low, High, 0, 0, 0]);
            Compare("write no disk", 2, [3, 1, Low, High, 0, 0, 0]);
            Compare("format no disk", 3, [1, 1]);
            Compare("reset no disk", 4, [3, 1, Low, High, 0]);
            ComparePro("ProDOS status, no disk", 0, 0x50);
            ComparePro("ProDOS read, no disk", 1, 0x50);
        }

        void Insert(int drive, Disk35Format format, bool isReadOnly)
        {
            Disk35Disk ours = Patterned(format);
            Disk35Disk firmwares = Patterned(format);
            ours.IsReadOnly = isReadOnly;
            firmwares.IsReadOnly = isReadOnly;
            simple.Bus.Disk35.Drives[drive].Insert(ours, "disk", "PO");
            Card(hardware).GetDrive(drive + 1).Insert(firmwares);
        }

        void Compare(string name, byte command, int[] list, byte[]? buffer = null) =>
            CompareCalls(name, machine => SmartPort(machine, command, list), buffer);

        void ComparePro(string name, int command, int unit) =>
            CompareCalls(name, machine => ProDOS(machine, command, unit));

        static ProcessorRegisters ProDOS(Apple2Machine machine, int command, int unit)
        {
            Poke(machine, 0x42, [(byte)command, (byte)unit, Low, High, 0, 0]);
            return Call(machine, [0x20, 0x1C, 0xC0 | Slot]);
        }

        void CompareCalls(string name, Func<Apple2Machine, ProcessorRegisters> call, byte[]? buffer = null)
        {
            string ours = Answer(simple);
            string firmwares = Answer(hardware);
            if (ours != firmwares) { differences.Add(name, (ours, firmwares)); }

            // The error, X and Y when there is none, and the buffer without the zeros at its end.
            string Answer(Apple2Machine machine)
            {
                byte[] before = new byte[512];
                buffer?.CopyTo(before, 0);
                Poke(machine, Buffer, before);
                ProcessorRegisters result = call(machine);
                result.Status.HasFlag(StatusRegister.Carry).Should().Be(result.Accumulator != 0, name);
                string memory = Convert.ToHexString(Memory(machine).AsSpan().TrimEnd((byte)0));
                string moved = result.Accumulator == 0 ? $" {result.Y:X2}{result.X:X2}" : "";
                return $"{result.Accumulator:X2}{moved} {memory}".TrimEnd();
            }
        }
    }

    /// <summary>
    ///  Apple's firmware as it is with SmartPort's tagged blocks. WRITE writes one. READ goes the same way: it gives the
    ///  caller what is in the card's buffer for the sector, here the last block written, and writes that to the disk
    ///  (docs/conversions/Disk35.md).
    /// </summary>
    [TestMethod]
    public void ATaggedReadWritesTheBlock()
    {
        Apple2Machine machine = Machine();
        SonyDrive drive = Card(machine).GetDrive(1);
        drive.Insert(Patterned(Disk35Format.Gcr400));
        byte[] tagged = [.. Enumerable.Range(0, 524).Select(i => (byte)((i * 7) + 1))];

        // Track 0's first sector.
        Poke(machine, Buffer, tagged);
        SmartPort(machine, command: 9, [4, 1, Low, High, 0x0C, 2, 0, 0, 0]).Accumulator.Should().Be(0);
        OnDisk(0).Should().Equal(tagged[12..]);

        // Track 1's first sector, which has the same buffer.
        byte[] before = OnDisk(12);
        before.Should().NotEqual(tagged[12..]);
        Poke(machine, Buffer, new byte[524]);
        SmartPort(machine, command: 8, [4, 1, Low, High, 0x0C, 2, 12, 0, 0]).Accumulator.Should().Be(0);
        Memory(machine).Should().Equal(tagged[..512]);

        // The call returns with the data; the card is done with the write once it takes another command.
        SmartPort(machine, command: 0, [3, 0, Low, High, 0]).Accumulator.Should().Be(0);
        OnDisk(12).Should().Equal(tagged[12..]);

        byte[] OnDisk(uint block)
        {
            byte[] bytes = new byte[512];
            (drive.Disk ?? throw new InvalidOperationException("The disk is out.")).ReadBlock(block, bytes);
            return bytes;
        }
    }

    /// <summary>
    ///  A tagged WRITE whose buffer is the upper half of the window runs 12 bytes past it, over the start of the host's
    ///  code at $CC00, so no call after it returns: a bug of Apple's, not of the card's memory map.
    /// </summary>
    [TestMethod]
    public void ATaggedWriteCanOverwriteTheHostsCode()
    {
        Apple2Machine machine = Machine();
        Card(machine).GetDrive(1).Insert(Patterned(Disk35Format.Gcr400));
        byte[] tagged = [.. Enumerable.Repeat((byte)0xE7, 524)];
        Poke(machine, Buffer, tagged);
        SmartPort(machine, command: 9, [4, 1, Low, High, 0x0C, 2, 0, 0, 0]).Accumulator.Should().Be(0);
        Card(machine).Ram[0x7C08].Should().Be(0x60, "the RTS a call finds its slot with");
        SmartPort(machine, command: 9, [4, 1, Low, High, 0x0C, 2, 1, 0, 0]).Accumulator.Should().Be(0);
        Card(machine).Ram[0x7C00..0x7C0C].ToArray().Should().OnlyContain(value => value == 0xE7);
        Card(machine).Ram[0x7C0C].Should().NotBe(0xE7);
    }

    /// <summary>
    ///  At power on the IIe's startup scan finds the card, whose firmware reads the boot block of the first drive's disk
    ///  and runs it with X the slot's number times 16, as ProDOS's boot block expects.
    /// </summary>
    /// <param name="format">The disk's format.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr800)]
    [DataRow(Disk35Format.Mfm1440)]
    public void TheStartupScanBootsTheCard(Disk35Format format)
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallSuperDrive(Slot, s_firmware.Value);
        Disk35Disk disk = Disk35Disk.Blank(format);

        // One block; STX $0300, INC $0301, then a branch to itself.
        byte[] boot = new byte[512];
        ((ReadOnlySpan<byte>)[0x01, 0x8E, 0x00, 0x03, 0xEE, 0x01, 0x03, 0x80, 0xFE]).CopyTo(boot);
        disk.WriteBlock(0, boot);
        Card(machine).GetDrive(1).Insert(disk);
        machine.Bus.SetRam(auxiliary: false, 0x0301, 0);
        RunUntil(machine, () => machine.Processor.Registers.ProgramCounter == 0x0807);
        machine.Bus.Peek(0x0300).Should().Be(Slot << 4);
        machine.Bus.Peek(0x0301).Should().Be(1);
        machine.Bus.Peek(0x0800).Should().Be(1);
    }

    /// <summary>
    ///  Apple's diagnostics, as $C50D starts them, pass every test of the card: its RAM as the host sees it, its ROM's
    ///  sums, the SWIM's registers and its RAM; and they list the drives and their disks. E ends them, and the card starts again and takes calls.
    /// </summary>
    [TestMethod]
    public void TheDiagnosticsPass()
    {
        Apple2Machine machine = Machine();
        Card(machine).GetDrive(1).Insert(Patterned(Disk35Format.Gcr800));
        Disk35Disk locked = Patterned(Disk35Format.Mfm1440);
        locked.IsReadOnly = true;
        Card(machine).GetDrive(2).Insert(locked);
        SmartPort(machine, command: 0, [3, 0, Low, High, 0]).Accumulator.Should().Be(0);
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0xC50D };
        RunUntil(machine, () => Screen(machine).Any(line => line.Contains("Press E", StringComparison.Ordinal)));
        Screen(machine).Select(line => line.TrimEnd()).Should().ContainInOrder(
            "Slot #5",
            "Card pseudoROM-PASS",
            "Card ROM CRC-PASS",
            "Card ROM Checksum-PASS",
            "SWIM Regs.-PASS",
            "Card RAM-PASS",
            "Host/Card shared data-PASS",
            "Host RAM-PASS",
            "# Unit        Volume  W/P   Drives=2",
            "1 Apple FDHD  800K    NO",
            "2 Apple FDHD  1440K   YES");

        // The host starts cold, finds no boot block and goes to BASIC.
        machine.Bus.QueueKey((byte)'E');
        RunUntil(machine, () => Screen(machine).Any(line => line.StartsWith(']')));

        // The IIe reads the keyboard in its internal ROM, so the slots' ROMs may be off here: SLOTCXROM ($C006).
        machine.Bus.Write(0xC006, 0);
        SmartPort(machine, command: 0, [3, 0, Low, High, 0]).Accumulator.Should().Be(0);
    }

    /// <summary>
    ///  ProDOS 8 boots from A2DeskTop's 800K disk through Apple's firmware, and finds both drives.
    /// </summary>
    [TestMethod]
    public void BootsProDOSFromAn800KDisk()
    {
        string path = Path.Join(ExternalTestData.Root, "disks", "a2desktop", "A2DeskTop-1.5-en_800k.po");
        if (!File.Exists(path)) { Assert.Inconclusive($"A2DeskTop's 800K disk ({path}) is missing."); }

        Apple2Machine machine = Machine();
        Card(machine).GetDrive(1).Insert(Disk35Disk.Load(File.ReadAllBytes(path), writeProtected: true));
        Card(machine).GetDrive(2).Insert(Disk35Disk.Blank(Disk35Format.Gcr800));
        machine.Reset();
        RunUntil(machine, () => DeviceList(machine).Contains((byte)0xD0));
        DeviceList(machine).Should().Contain((byte[])[0x50, 0xD0]);
    }

    // ProDOS's device list, $BF32 for $BF31 + 1 entries, each its slot and drive alone.
    private static byte[] DeviceList(Apple2Machine machine)
    {
        int count = machine.Bus.Peek(0xBF31) + 1;
        return count > 14 ? [] : [.. Enumerable.Range(0, count).Select(i => (byte)(machine.Bus.Peek((ushort)(0xBF32 + i)) & 0xF0))];
    }

    // Runs until something is so, looking about a hundred times a second.
    private static void RunUntil(Apple2Machine machine, Func<bool> isDone)
    {
        for (int i = 0; i < StartLimit; i += 10_000)
        {
            machine.Run(cycles: 10_000);
            if (isDone()) { return; }
        }

        throw new InvalidOperationException(
            $"It did not happen; the host is at ${machine.Processor.Registers.ProgramCounter:X4}, with\n"
                + string.Join('\n', Screen(machine)));
    }

    // The 40-column text screen's lines.
    private static string[] Screen(Apple2Machine machine) =>
        [.. Enumerable.Range(0, 24).Select(row => string.Concat(Enumerable.Range(0, 40).Select(column =>
            (char)(machine.Bus.Peek((ushort)(0x400 + ((row % 8) * 0x80) + ((row / 8) * 40) + column)) & 0x7F))))];

    private static Apple2Machine Machine()
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Run(cycles: 7);
        machine.Bus.InstallSuperDrive(Slot, s_firmware.Value);

        // The card's first instructions put the slot page in its RAM, long before a host's firmware looks at a slot.
        machine.Run(cycles: 2_000);
        return machine;
    }

    private static Apple2SuperDriveCard Card(Apple2Machine machine) =>
        machine.Bus.SuperDrive ?? throw new InvalidOperationException("The card is not installed.");

    // Runs until the card waits for a command.
    private static void Start(Apple2Machine machine)
    {
        for (int i = 0; i < StartLimit; i += 1_000)
        {
            machine.Run(cycles: 1_000);
            if ((Card(machine).Ram[0] & 0x80) != 0) { return; }
        }

        throw new InvalidOperationException(
            $"The card did not start; it is at ${Card(machine).Processor.Registers.ProgramCounter:X4}.");
    }

    // Calls the SmartPort entry with a command and a parameter list, and returns the registers.
    private static ProcessorRegisters SmartPort(Apple2Machine machine, byte command, int[] list)
    {
        Poke(machine, List, [.. list.Select(value => (byte)value)]);

        // An extended call's list address takes four bytes.
        byte[] call = [0x20, 0x1F, 0xC0 | Slot, command, List & 0xFF, List >> 8, 0, 0];
        return Call(machine, (command & 0x40) != 0 ? call : call[..6]);
    }

    // Runs a call, its JSR and what follows it, at Caller.
    private static ProcessorRegisters Call(Apple2Machine machine, byte[] call)
    {
        Poke(machine, Caller, call);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = new()
        {
            ProgramCounter = Caller,
            StackPointer = 0xF0,
            Status = StatusRegister.Unused
        };

        for (int i = 0; i < StartLimit; i++)
        {
            machine.StepInstruction();
            if (machine.Processor.Registers.ProgramCounter == Caller + call.Length)
            {
                return machine.Processor.Registers;
            }
        }

        throw new InvalidOperationException(
            $"The call did not return; the host is at ${machine.Processor.Registers.ProgramCounter:X4} and the card at "
                + $"${machine.Bus.SuperDrive?.Processor.Registers.ProgramCounter:X4}.");
    }

    // Runs about three seconds with the host in a loop.
    private static void Wait(Apple2Machine machine)
    {
        Poke(machine, Caller, [0x4C, Caller & 0xFF, Caller >> 8]);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Caller };
        machine.Run(cycles: 3_000_000);
    }

    // Reads or writes a block of unit 1 at Buffer, and returns the error.
    private static byte Block(Apple2Machine machine, byte command, int block) =>
        SmartPort(machine, command, [3, 1, Buffer & 0xFF, Buffer >> 8, block & 0xFF, block >> 8, 0]).Accumulator;

    private static byte[] Memory(Apple2Machine machine) =>
        [.. Enumerable.Range(0, 512).Select(i => machine.Bus.Peek((ushort)(Buffer + i)))];

    // A disk whose blocks all differ.
    private static Disk35Disk Patterned(Disk35Format format)
    {
        byte[] image = new byte[Disk35Disk.BlocksOf(format) * 512];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)((i * 31) ^ (i >> 9) ^ (i >> 13)); }
        return Disk35Disk.Load(image);
    }

    private static void Poke(Apple2Machine machine, ushort address, byte[] bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(address + i), bytes[i]);
        }
    }

    /// <summary>
    ///  Assembles the card's EPROM from the source of Apple's firmware.
    /// </summary>
    /// <returns>The EPROM's 32K.</returns>
    internal static byte[] Assemble()
    {
        string path = Path.Join(s_inputs, "Disk35", "Disk35Controller.asm");
        AssemblyOptions options = new(ProcessorVariant.Wdc65C02, origin: 0x8000, 0x8000)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);
        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }
}
