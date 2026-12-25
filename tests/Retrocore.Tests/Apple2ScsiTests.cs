// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Apple II SCSI Card: its ports, banks and bus, and Apple's firmware starting ProDOS from hard disks.
/// </summary>
[TestClass]
public sealed class Apple2ScsiTests
{
    // The card's ports in slot 7.
    private const ushort Port = 0xC0F0;
    private const ushort Dma = Port + 8;
    private const ushort Switches = Port + 9;
    private const ushort Latch = Port + 0xA;
    private const ushort Reset = Port + 0xB;
    private const ushort DmaRequest = Port + 0xE;

    private const string ProDos = "Apple_ProDOS";
    private const int VolumeBlocks = 280;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));

    /// <summary>
    ///  The latch chooses the 1K banks of the ROM and the memory, and which half's first page the slot's page shows; the
    ///  machine's reset clears it and leaves the memory.
    /// </summary>
    [TestMethod]
    public void TheLatchChoosesTheBanks()
    {
        Apple2Machine machine = Machine();
        Apple2ScsiCard card = machine.Bus.InstallScsi(7, MarkedRom());
        machine.Bus.ReadArea(0xCC00).Should().Be(Apple2MemoryArea.None);
        for (int bank = 0; bank < 16; bank++)
        {
            machine.Bus.Write(Latch, (byte)(bank | ((bank & 7) << 4)));
            card.Latch.Should().Be((byte)(bank | ((bank & 7) << 4)));
            machine.Bus.Read(0xC700).Should().Be((byte)(bank < 8 ? 0 : 0x20), "the page is the start of either half");
            machine.Bus.Read(0xCC00).Should().Be((byte)(bank * 4));
            machine.Bus.Read(0xCF00).Should().Be((byte)((bank * 4) + 3));
            if (bank < 8) { machine.Bus.Write(0xC8AA, (byte)(0xA0 | bank)); }
            machine.Bus.Read(0xC8AA).Should().Be((byte)(0xA0 | (bank & 7)));
        }

        // A debugger tells the memory from the ROM, and changes only the memory.
        machine.Bus.ReadArea(0xCBFF).Should().Be(Apple2MemoryArea.CardRam);
        machine.Bus.WriteArea(0xCBFF).Should().Be(Apple2MemoryArea.CardRam);
        machine.Bus.ReadArea(0xCC00).Should().Be(Apple2MemoryArea.CardRom);
        machine.Bus.WriteArea(0xCC00).Should().Be(Apple2MemoryArea.None);
        machine.Bus.PokeArea(Apple2MemoryArea.CardRam, 0xC8AB, 0x12).Should().BeTrue();
        machine.Bus.Read(0xC8AB).Should().Be(0x12);
        machine.Bus.PokeArea(Apple2MemoryArea.CardRam, 0xCC00, 0x12).Should().BeFalse();
        machine.Bus.PeekArea(Apple2MemoryArea.CardRom, 0xC8AB, out _).Should().BeFalse();
        machine.Bus.PeekArea(Apple2MemoryArea.CardRom, 0xCC00, out byte value).Should().BeTrue();
        value.Should().Be(0x3C);

        machine.Bus.Write(0xCC00, 0x55);
        machine.Bus.Read(0xCC00).Should().Be(0x3C, "the ROM takes no writes");
        machine.Reset();
        card.Latch.Should().Be(0);
        machine.Bus.Read(0xC700);
        machine.Bus.Read(0xC8AA).Should().Be(0xA0);
        machine.Bus.Read(0xCFFF);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
    }

    /// <summary>
    ///  The switches give the card's ID as a bit; the ports that nothing answers at read as ones, and a read of the
    ///  latch's sets it to them.
    /// </summary>
    [TestMethod]
    public void ThePortsBesideTheChipAnswer()
    {
        Apple2Machine machine = Machine();
        Apple2ScsiCard card = machine.Bus.InstallScsi(7, MarkedRom());
        machine.Bus.Read(Switches).Should().Be(0x80);
        machine.Bus.Read(DmaRequest).Should().Be(0x7F, "there is no DRQ");
        foreach (int port in (int[])[0xC, 0xD, 0xF]) { machine.Bus.Read((ushort)(Port + port)).Should().Be(0xFF); }
        card.Latch.Should().Be(0);
        machine.Bus.Peek(Latch).Should().Be(0xFF);
        card.Latch.Should().Be(0, "a debugger's look changes nothing");
        machine.Bus.Read(Latch).Should().Be(0xFF);
        card.Latch.Should().Be(0xFF);
    }

    /// <summary>
    ///  A block comes from a disk through the port with the chip's DACK, while DRQ is up, and goes back the same way.
    /// </summary>
    [TestMethod]
    public void BlocksMoveThroughTheDmaPort()
    {
        Apple2Machine machine = Machine();
        Apple2ScsiCard card = machine.Bus.InstallScsi(7, MarkedRom(), disks: 2);
        byte[] blocks = new byte[4 * 512];
        for (int i = 0; i < blocks.Length; i++) { blocks[i] = (byte)(i * 7); }
        card.Disks[1].Insert(new MemoryBlockDevice(blocks, isReadOnly: false));
        Select(6).Should().BeFalse("the first place is empty");
        Select(5).Should().BeTrue();
        Send(0x08, 0, 0, 2, 1, 0);
        Write(3, 1);
        Write(2, 2);
        Write(7, 0);
        byte[] block = new byte[512];
        for (int i = 0; i < block.Length; i++)
        {
            machine.Bus.Read(DmaRequest).Should().Be(0xFF);
            block[i] = machine.Bus.Read(Dma);
        }

        block.Should().Equal(blocks[1024..1536]);
        machine.Bus.Read(DmaRequest).Should().Be(0x7F);
        Finish();
        card.Disks[1].LastBlock.Should().Be(2);

        Select(5).Should().BeTrue();
        Send(0x0A, 0, 0, 3, 1, 0);
        Write(3, 0);
        Write(2, 2);
        Write(1, 1);
        Write(5, 0);
        foreach (byte value in block) { machine.Bus.Write(Dma, value); }
        Finish();
        byte[] written = new byte[512];
        card.Disks[1].Disk?.ReadBlock(3, written);
        written.Should().Equal(block);

        // An access to the reset port clears the chip's registers.
        Write(3, 7);
        machine.Bus.Read(Port + 3).Should().Be(7);
        machine.Bus.Read(Reset);
        machine.Bus.Read(Port + 3).Should().Be(0);

        void Write(int register, byte value) => machine.Bus.Write((ushort)(Port + register), value);

        bool Select(int id)
        {
            Write(3, 0);
            Write(0, (byte)(0x80 | (1 << id)));
            Write(1, 0x05);
            bool answers = (machine.Bus.Read(Port + 4) & 0x40) != 0;
            Write(1, 0);
            return answers;
        }

        void Send(params ReadOnlySpan<byte> command)
        {
            Write(3, 2);
            foreach (byte value in command)
            {
                Write(0, value);
                Write(1, 0x01);
                Write(1, 0x11);
                Write(1, 0);
            }
        }

        void Finish()
        {
            Write(2, 0);
            Write(1, 0);
            foreach (byte phase in (byte[])[3, 7])
            {
                Write(3, phase);
                machine.Bus.Read(Port).Should().Be(0);
                Write(1, 0x10);
                Write(1, 0);
            }
        }
    }

    /// <summary>
    ///  A card has from one to seven places, with IDs from 6 down, in any slot that is free, and leaves with its disks.
    /// </summary>
    [TestMethod]
    public void CardsHaveTheirPlaces()
    {
        Apple2Machine machine = Machine();
        machine.Bus.InstallScsi(5, MarkedRom(), Apple2ScsiCard.MostDisks).Disks.Select(disk => disk.Id)
            .Should().Equal(Enumerable.Range(0, 7).Select(id => $"slot5scsi{6 - id}"));

        Apple2ScsiCard card = machine.Bus.InstallScsi(7, MarkedRom());
        machine.Devices.Should().Contain(card.Disks[0]);
        card.Disks[0].Insert(new MemoryBlockDevice(new byte[512]));
        machine.Bus.RemoveScsi(7);
        machine.Bus.ScsiIn(7).Should().BeNull();
        card.Disks[0].Media.Should().BeNull();
        machine.Bus.IsSlotFree(7).Should().BeTrue();
        ((Action)(() => machine.Bus.RemoveScsi(7))).Should().Throw<InvalidOperationException>();
        ((Action)(() => machine.Bus.InstallScsi(5, MarkedRom()))).Should().Throw<InvalidOperationException>("the slot has a card");
        ((Action)(() => machine.Bus.InstallScsi(7, new byte[0x2000]))).Should().Throw<ArgumentException>();
        ((Action)(() => machine.Bus.InstallScsi(7, MarkedRom(), disks: 8))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Apple's firmware starts a disk that is one ProDOS volume, and one with an Apple partition map from the map's
    ///  first ProDOS partition: at the startup scan on an enhanced IIe, and by <c>PR#7</c> on the older machines, whose
    ///  scan passes a SmartPort by. BASIC saves a program on it and runs it from there.
    /// </summary>
    /// <param name="model">The machine.</param>
    /// <param name="mapped">Whether the disk has a map.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIeEnhanced, false)]
    [DataRow(Apple2Model.IIeEnhanced, true)]
    [DataRow(Apple2Model.IIe, true)]
    [DataRow(Apple2Model.IIPlus, false)]
    public void StartsProDos(Apple2Model model, bool mapped)
    {
        byte[] rom = LoadRomOrSkip();
        byte[] volume = Apple2gsSystemDiskTests.BuildProDos8OrSkip(VolumeBlocks);
        Apple2Machine machine = Machine(model);
        if (model == Apple2Model.IIPlus) { machine.Bus.InstallLanguageCard(); }
        Apple2ScsiCard card = machine.Bus.InstallScsi(7, rom);
        byte[] image = mapped ? Mapped(volume) : volume;
        card.Disks[0].Insert(new MemoryBlockDevice([.. image], isReadOnly: false));
        machine.Reset();
        if (model != Apple2Model.IIeEnhanced)
        {
            RunUntil("]");
            Type("PR#7\r");
        }

        RunUntil("PRODOS BASIC", seconds: 20);
        Type("10 PRINT 355/113\rSAVE PI\rNEW\rRUN PI\r");
        RunUntil("3.14159292", seconds: 20);
        card.Disks[0].Media?.Changed.Should().BeTrue();
        if (mapped)
        {
            byte[] map = new byte[512];
            card.Disks[0].Disk?.ReadBlock(1, map);
            map.Should().Equal(image[512..1024], "the volume's blocks are the partition's");
        }

        void Type(string text)
        {
            foreach (char key in text) { machine.Bus.QueueKey((byte)key); }
        }

        void RunUntil(string text, int seconds = 5)
        {
            ulong end = machine.Bus.CycleCount + ((ulong)seconds * BasicMachines.IIeClock);
            while (!Screen(machine).Contains(text) && machine.Bus.CycleCount < end)
            {
                for (int i = 0; i < 50_000; i++) { machine.StepCycle(); }
            }

            Screen(machine).Should().Contain(text);
        }
    }

    /// <summary>
    ///  From a blank first disk the startup scan goes on to the next lower slot, here a Disk II's.
    /// </summary>
    [TestMethod]
    public void ABlankDiskGoesOnWithTheScan()
    {
        Apple2Machine machine = Machine();
        machine.Bus.InstallScsi(7, LoadRomOrSkip()).Disks[0].Insert(new MemoryBlockDevice(new byte[280 * 512]));
        machine.Bus.InstallDiskII(6, SdkModules.BuildDiskII(sectors: 16, s_inputs));
        byte[] image = new byte[35 * 16 * 256];
        byte[] boot =
        [
            0x01,                   // one sector to read
            0x86, 0x06,             // STX $06
            0x4C, 0x03, 0x08        // JMP *
        ];

        boot.CopyTo(image, 0);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(image, proDosOrder: false), "boot", "DSK");
        machine.Reset();
        ulong end = machine.Bus.CycleCount + (10UL * BasicMachines.IIeClock);
        while (machine.Bus.Peek(0x06) != 0x60 && machine.Bus.CycleCount < end) { machine.StepCycle(); }
        machine.Bus.Peek(0x06).Should().Be(0x60, "slot 6's disk started");
    }

    /// <summary>
    ///  The Apple IIgs starts ProDOS 8 from the card in slot 7.
    /// </summary>
    [TestMethod]
    public void StartsTheAppleIIgs()
    {
        byte[] rom = LoadRomOrSkip();
        byte[] volume = Apple2gsSystemDiskTests.BuildProDos8OrSkip(VolumeBlocks);
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(Apple2gsRomVersion.Rom01);
        machine.Bus.MegaII.Slots.InstallScsi(7, rom).Disks[0].Insert(new MemoryBlockDevice(volume, isReadOnly: false));
        machine.RunUntil("PRODOS BASIC", seconds: 40);
    }

    /// <summary>
    ///  Loads Apple's ROM for the card, revision C, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static byte[] LoadRomOrSkip() => File.ReadAllBytes(FindRomOrSkip());

    /// <summary>
    ///  Finds Apple's ROM for the card: 341-0437-A, in <c>RETROCORE_APPLE2_CARD_ROMS</c> or the test cache's
    ///  <c>apple2-card-roms</c>.
    /// </summary>
    /// <returns>The dump's path.</returns>
    public static string FindRomOrSkip()
    {
        string folder = Environment.GetEnvironmentVariable("RETROCORE_APPLE2_CARD_ROMS")
            ?? Path.Join(ExternalTestData.Root, "apple2-card-roms");

        string path = Path.Join(folder, "341-0437-A.bin");
        if (!File.Exists(path)) { Assert.Inconclusive($"The Apple II SCSI Card's ROM dump ({path}) is missing."); }
        return path;
    }

    /// <summary>
    ///  Makes a ROM whose every page is full of its own number.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static byte[] MarkedRom() => [.. Enumerable.Range(0, Apple2ScsiCard.RomSize).Select(i => (byte)(i >> 8))];

    private static Apple2Machine Machine(Apple2Model model = Apple2Model.IIeEnhanced) => new(
        model,
        model == Apple2Model.IIeEnhanced ? s_roms.Value : SdkModules.BuildRoms(model, s_inputs, autostart: true));

    // A disk with a partition map whose ProDOS partition has a volume, after a partition of another kind.
    private static byte[] Mapped(byte[] volume)
    {
        const int First = 64;
        const int Other = 16;
        byte[] disk = new byte[(First + Other + VolumeBlocks) * 512];
        "ER"u8.CopyTo(disk);
        BinaryPrimitives.WriteUInt16BigEndian(disk.AsSpan(2), 512);
        BinaryPrimitives.WriteUInt32BigEndian(disk.AsSpan(4), (uint)(disk.Length / 512));
        Entry(1, 1, First - 1, "Apple_partition_map");
        Entry(2, First, Other, "Apple_HFS");
        Entry(3, First + Other, VolumeBlocks, ProDos);
        volume.CopyTo(disk, (First + Other) * 512);
        return disk;

        void Entry(int block, int start, int size, string type)
        {
            Span<byte> entry = disk.AsSpan(block * 512, 512);
            "PM"u8.CopyTo(entry);
            BinaryPrimitives.WriteInt32BigEndian(entry[4..], 3);
            BinaryPrimitives.WriteInt32BigEndian(entry[8..], start);
            BinaryPrimitives.WriteInt32BigEndian(entry[12..], size);
            Encoding.ASCII.GetBytes(type, entry[48..]);
        }
    }

    // The 40-column text page's rows.
    private static string Screen(Apple2Machine machine) => string.Join('\n', Enumerable.Range(0, 24).Select(row =>
        new string([.. Enumerable.Range(0, 40).Select(column => (char)(machine.Bus.TextByte(row, column) & 0x7F))])));
}
