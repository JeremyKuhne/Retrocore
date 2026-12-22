// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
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
        byte[] call = [0x20, 0x1F, 0xC0 | Slot, command, List & 0xFF, List >> 8];
        Poke(machine, Caller, call);
        Poke(machine, List, [.. list.Select(value => (byte)value)]);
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
                + $"${Card(machine).Processor.Registers.ProgramCounter:X4}.");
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
