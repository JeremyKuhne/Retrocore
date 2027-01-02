// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68030;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh SE/30: what its board gives the 68030, and Apple's ROM and System on it.
/// </summary>
[TestClass]
public sealed class MacSe30Tests
{
    private const int Megabyte = 1 << 20;
    private const uint Via1 = 0x50F0_0000;
    private const uint Via2 = 0x50F0_2000;
    private const uint Scc = 0x50F0_4000;
    private const uint ScsiHandshake = 0x50F0_6000;
    private const uint Scsi = 0x50F1_0000;
    private const uint Sound = 0x50F1_4000;
    private const uint Swim = 0x50F1_6000;
    private const uint VideoRam = 0xFE00_0000;

    // A VIA's registers.
    private const uint PortB = 0x0000;
    private const uint DirectionB = 0x0400;
    private const uint DirectionA = 0x0600;
    private const uint Timer1Low = 0x0800;
    private const uint Timer1High = 0x0A00;
    private const uint AuxiliaryControl = 0x1600;
    private const uint InterruptFlags = 0x1A00;
    private const uint InterruptEnable = 0x1C00;
    private const uint PortA = 0x1E00;

    private static readonly M68030BusAccess s_byte = new(5, 1);
    private static readonly M68030BusAccess s_long = new(5, 4);

    /// <summary>
    ///  Each region of the addresses, and what repeats in it.
    /// </summary>
    /// <param name="address">The physical address.</param>
    /// <param name="area">What answers there.</param>
    [TestMethod]
    [DataRow(0x0000_0000u, MacSe30MemoryArea.Ram)]
    [DataRow(0x3FFF_FFFFu, MacSe30MemoryArea.Ram)]
    [DataRow(0x4000_0000u, MacSe30MemoryArea.Rom)]
    [DataRow(0x4FFF_FFFFu, MacSe30MemoryArea.Rom)]
    [DataRow(0x5000_0000u, MacSe30MemoryArea.Via1)]
    [DataRow(0x50F0_0000u, MacSe30MemoryArea.Via1)]
    [DataRow(0x50F0_2000u, MacSe30MemoryArea.Via2)]
    [DataRow(0x50F0_4000u, MacSe30MemoryArea.Scc)]
    [DataRow(0x50F0_6000u, MacSe30MemoryArea.ScsiHandshake)]
    [DataRow(0x50F0_8000u, MacSe30MemoryArea.None)]
    [DataRow(0x50F1_0000u, MacSe30MemoryArea.Scsi)]
    [DataRow(0x50F1_2000u, MacSe30MemoryArea.ScsiData)]
    [DataRow(0x50F1_4000u, MacSe30MemoryArea.Sound)]
    [DataRow(0x50F1_6000u, MacSe30MemoryArea.Swim)]
    [DataRow(0x50F1_8000u, MacSe30MemoryArea.Expansion)]
    [DataRow(0x5100_0000u, MacSe30MemoryArea.None)]
    [DataRow(0xF900_0000u, MacSe30MemoryArea.None)]
    [DataRow(0xFE00_8040u, MacSe30MemoryArea.VideoRam)]
    [DataRow(0xFE0F_E000u, MacSe30MemoryArea.VideoRom)]
    [DataRow(0xFEFF_FFFFu, MacSe30MemoryArea.VideoRom)]
    public void Decoding(uint address, MacSe30MemoryArea area)
    {
        MacSe30Bus bus = WithoutOverlay();
        bus.Area(address).Should().Be(area);
        if (area != MacSe30MemoryArea.None) { return; }
        bus.Read(address, s_long, out uint value).Ending.Should().Be(BusEnding.BusError);
        value.Should().Be(uint.MaxValue);
        bus.Write(address, s_long, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Peek(address).Should().Be(0xFF);
    }

    /// <summary>
    ///  From reset the ROM is at 0 until PA4 of VIA 1 is driven low, and again after the next reset.
    /// </summary>
    [TestMethod]
    public void Overlay()
    {
        MacSe30Bus bus = Create();
        bus.IsOverlaid.Should().BeTrue();
        ReadLong(bus, 0x10).Should().Be(0x10111213);
        bus.Write(0x10, s_long, 0xAABBCCDD).Ending.Should().Be(BusEnding.Acknowledged);
        bus.Ram[0x10].Should().Be(0);

        Write(bus, Via1 + PortA, 0x00);
        Write(bus, Via1 + DirectionA, 0x10);
        bus.IsOverlaid.Should().BeFalse();
        ReadLong(bus, 0x10).Should().Be(0);
        ReadLong(bus, 0x4004_0010).Should().Be(0x10111213, "the ROM repeats");
        bus.Reset();
        bus.IsOverlaid.Should().BeTrue();
    }

    /// <summary>
    ///  VIA 2's two outputs for the size of the chips choose the address line between the banks: with the right ones,
    ///  all memory is there once.
    /// </summary>
    /// <param name="megabytes">The size of memory.</param>
    /// <param name="chips">PA6 and PA7.</param>
    /// <param name="second">Where the second bank starts, in megabytes, or 0 without one.</param>
    [TestMethod]
    [DataRow(1, 0, 0)]
    [DataRow(2, 0, 1)]
    [DataRow(4, 1, 0)]
    [DataRow(5, 1, 4)]
    [DataRow(8, 1, 4)]
    [DataRow(32, 2, 16)]
    [DataRow(128, 3, 64)]
    public void MemoryBanks(int megabytes, int chips, int second)
    {
        MacSe30Bus bus = WithoutOverlay(megabytes);
        Write(bus, Via2 + PortA, (byte)(chips << 6));
        Write(bus, Via2 + DirectionA, 0xC0);
        uint last = ((uint)megabytes * Megabyte) - 4;
        bus.Write(0, s_long, 0x01020304);
        bus.Write(last, s_long, 0x05060708);
        BinaryPrimitives.ReadUInt32BigEndian(bus.Ram).Should().Be(0x01020304);
        BinaryPrimitives.ReadUInt32BigEndian(bus.Ram[^4..]).Should().Be(0x05060708);

        uint other = second == 0 ? (uint)megabytes * Megabyte : (uint)second * Megabyte;
        ReadLong(bus, other).Should().Be(second == 0 ? uint.MaxValue : 0, "the second bank is another");
        bus.TryPoke(3, 0x99).Should().BeTrue();
        bus.Peek(3).Should().Be(0x99);
    }

    /// <summary>
    ///  A write puts the bytes of its size at its address, and none in the next longword.
    /// </summary>
    /// <param name="offset">The address in the longword.</param>
    /// <param name="size">The bytes.</param>
    /// <param name="expected">The longword after it.</param>
    [TestMethod]
    [DataRow(0, 1, 0x11000000u)]
    [DataRow(1, 2, 0x00223300u)]
    [DataRow(2, 2, 0x00003344u)]
    [DataRow(3, 4, 0x00000044u)]
    [DataRow(1, 3, 0x00223344u)]
    public void PartsOfALongword(int offset, int size, uint expected)
    {
        MacSe30Bus bus = WithoutOverlay();
        bus.Write(0x100 + (uint)offset, new M68030BusAccess(5, size), 0x11223344);
        ReadLong(bus, 0x100).Should().Be(expected);
        ReadLong(bus, 0x104).Should().Be(0);
    }

    /// <summary>
    ///  What each part has the 68030 wait beyond its two clocks, and the width of its port.
    /// </summary>
    [TestMethod]
    public void Waits()
    {
        MacSe30Bus bus = WithoutOverlay();
        bus.RunTo(1000);
        bus.Read(0, s_long, out _).Should().Be(new M68030BusResponse(2));
        bus.Read(0x4000_0000, s_long, out _).Should().Be(new M68030BusResponse(2));
        bus.Read(VideoRam, s_long, out _).Should().Be(new M68030BusResponse(2, M68030PortSize.Byte));
        M68030BusResponse sound = bus.Read(Sound, s_byte, out _);
        sound.WaitClocks.Should().Be(3);
        sound.Port.Should().Be(M68030PortSize.Byte);
        sound.IsCacheInhibited.Should().BeTrue();
        bus.Write(Sound, s_byte, 0).WaitClocks.Should().Be(2);
        bus.Read(Swim, s_byte, out _).WaitClocks.Should().Be(2);

        // The serial controller's recovery, from the end of the first access.
        bus.Read(Scc, s_byte, out _).WaitClocks.Should().Be(2);
        bus.Read(Scc, s_byte, out _).WaitClocks.Should().Be(2 + 4 + 35);

        // A VIA's cycle has the next whole period of the E clock.
        bus.RunTo(2000);
        bus.Read(Via1 + PortA, s_byte, out _).WaitClocks.Should().Be(18);
        bus.RunTo(2021);
        bus.Read(Via1 + PortA, s_byte, out _).WaitClocks.Should().Be(19 + 18);

        // Memory's refresh comes each 244 clocks.
        bus.RunTo(244 * 10);
        bus.Read(0, s_long, out _).WaitClocks.Should().Be(2 + 4);
        bus.RunTo((244 * 10) + 3);
        bus.Write(0, s_long, 0).WaitClocks.Should().Be(2 + 1);

        M68030BusResponse unanswered = bus.Read(ScsiHandshake, s_byte, out _);
        unanswered.Ending.Should().Be(BusEnding.BusError);
        unanswered.WaitClocks.Should().Be(4_151_808, "265 ms");
    }

    /// <summary>
    ///  The video shows either of its two screens, the main one from <c>$8040</c>, with a 1 black.
    /// </summary>
    [TestMethod]
    public void VideoShowsEitherScreen()
    {
        MacSe30Bus bus = WithoutOverlay();
        Write(bus, VideoRam + 0x8040, 0x80);
        Write(bus, VideoRam + 0xF_0000 - 0x1_0000 + 0x40 + 1, 0x01);
        byte[] pixels = new byte[512 * 342 * 4];
        bus.Video.Render(pixels, scanned: false);
        pixels.AsSpan(0, 8).ToArray().Should().Equal(0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);

        Write(bus, Via1 + PortA, 0x00);
        Write(bus, Via1 + DirectionA, 0x50);
        bus.Video.ShowsAlternateScreen.Should().BeTrue();
        bus.Video.Render(pixels, scanned: false);
        pixels[0].Should().Be(0xFF);
        pixels[15 * 4].Should().Be(0);

        // The scanned picture has it once the beam has been there.
        bus.Video.Render(pixels, scanned: true);
        pixels[15 * 4].Should().Be(0xFF);
        bus.RunTo(MacSe30Video.ClocksPerFrame);
        bus.Video.Render(pixels, scanned: true);
        pixels[15 * 4].Should().Be(0);
        bus.Peek(0xFEFF_E005).Should().Be(5, "the declaration ROM");
    }

    /// <summary>
    ///  The video interrupts through VIA 2's CA1 at each blanking while PB6 of VIA 1 is low, and its going high ends the
    ///  interrupt. PA5 of VIA 2 is low meanwhile.
    /// </summary>
    [TestMethod]
    public void VideoInterrupts()
    {
        MacSe30Bus bus = WithoutOverlay();
        Write(bus, Via2 + InterruptEnable, 0x82);
        Write(bus, Via1 + DirectionB, 0x40);
        Write(bus, Via1 + PortB, 0x40);
        bus.RunTo(MacSe30Video.ClocksPerFrame + 40);
        bus.InterruptLevel.Should().Be(0);

        Write(bus, Via1 + PortB, 0x00);
        bus.RunTo((2 * MacSe30Video.ClocksPerFrame) - 40);
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo((2 * MacSe30Video.ClocksPerFrame) + 40);
        bus.InterruptLevel.Should().Be(2);
        (Read(bus, Via2 + PortA) & 0x20).Should().Be(0);

        Write(bus, Via1 + PortB, 0x40);
        Write(bus, Via2 + InterruptFlags, 0x02);
        bus.InterruptLevel.Should().Be(0);
        (Read(bus, Via2 + PortA) & 0x20).Should().Be(0x20);
    }

    /// <summary>
    ///  VIA 2's timer 1 makes its PB7 a square wave, which is VIA 1's CA1: the system's vertical blanking.
    /// </summary>
    [TestMethod]
    public void TimerMakesTheVerticalBlanking()
    {
        const int Count = 6510;
        MacSe30Bus bus = WithoutOverlay();
        Write(bus, Via2 + DirectionB, 0x80);
        Write(bus, Via2 + AuxiliaryControl, 0xC0);
        Write(bus, Via2 + Timer1Low, Count & 0xFF);
        Write(bus, Via2 + Timer1High, Count >> 8);
        Write(bus, Via1 + InterruptEnable, 0x82);

        const ulong Period = 2 * (Count + 2) * MacSe30Bus.ClocksPerViaCycle;
        List<ulong> times = [];
        for (ulong clock = bus.Clock; times.Count < 3; clock += 20)
        {
            bus.RunTo(clock);
            if (bus.InterruptLevel != 1) { continue; }
            times.Add(clock);
            Write(bus, Via1 + InterruptFlags, 0x02);
        }

        (times[2] - times[1]).Should().BeInRange(Period - 20, Period + 20, "60.15 times a second");
    }

    /// <summary>
    ///  The highest of the interrupts goes to the 68030: the switch, the serial controller, VIA 2 and VIA 1, each with
    ///  its autovector.
    /// </summary>
    [TestMethod]
    public void InterruptLevels()
    {
        MacSe30Bus bus = WithoutOverlay();
        Write(bus, Via1 + InterruptEnable, 0xC0);
        Write(bus, Via1 + Timer1Low, 4);
        Write(bus, Via1 + Timer1High, 0);
        bus.RunTo(bus.Clock + 200);
        bus.InterruptLevel.Should().Be(1);
        Write(bus, Via2 + InterruptEnable, 0xC0);
        Write(bus, Via2 + Timer1Low, 4);
        Write(bus, Via2 + Timer1High, 0);
        bus.RunTo(bus.Clock + 200);
        bus.InterruptLevel.Should().Be(2);

        // The printer port's transmitter, whose buffer empties.
        foreach (byte value in (ReadOnlySpan<byte>)[9, 0x08, 4, 0x44, 11, 0x50, 12, 0, 13, 0, 14, 1, 1, 2, 5, 0x68])
        {
            Write(bus, Scc, value);
        }

        Write(bus, Scc + 4, 0x55);
        bus.RunTo(bus.Clock + 100_000);
        bus.InterruptLevel.Should().Be(4);
        bus.InterruptSwitch = true;
        bus.InterruptLevel.Should().Be(7);
        bus.Read(0xFFFF_FFFF, new M68030BusAccess(7, 1), out _).Ending.Should().Be(BusEnding.Peripheral);
        bus.Read(0x0002_0000, new M68030BusAccess(7, 1), out _).Ending.Should().Be(BusEnding.BusError);
    }

    /// <summary>
    ///  VIA 2's PB0 low is the 68030's CDIS.
    /// </summary>
    [TestMethod]
    public void Via2TurnsTheCachesOff()
    {
        MacSe30Machine machine = new(Pattern(MacSe30Bus.RomSize), new byte[MacSe30Bus.VideoRomSize], new byte[1024]);
        machine.Processor.CachesDisabled.Should().BeFalse();
        Write(machine.Bus, Via2 + DirectionB, 0x01);
        machine.Processor.CachesDisabled.Should().BeTrue();
        Write(machine.Bus, Via2 + PortB, 0x01);
        machine.Processor.CachesDisabled.Should().BeFalse();
    }

    /// <summary>
    ///  The sound chip's buffer interrupts through VIA 2's CB1, and its sound is as loud as its volume says.
    /// </summary>
    /// <param name="volume">The volume, 0 to 7.</param>
    [TestMethod]
    [DataRow(7)]
    [DataRow(1)]
    [DataRow(0)]
    public void SoundInterruptsAndPlays(int volume)
    {
        MacSe30Bus bus = WithoutOverlay();
        PeakAudioSink sink = new();
        bus.Audio.Sink = sink;
        Write(bus, Via2 + InterruptEnable, 0x90);
        Write(bus, Sound + 0x801, 1);
        Write(bus, Sound + 0x806, (byte)(volume << 5));
        for (int i = 0; i < 600; i++) { Write(bus, Sound, 0xFF); }
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo(bus.Clock + (100 * 704));
        bus.InterruptLevel.Should().Be(2);
        Read(bus, Sound + 0x804).Should().Be(1);
        Write(bus, Via2 + InterruptFlags, 0x10);
        bus.InterruptLevel.Should().Be(0);

        // The filters take a little from the first samples and the rest.
        bus.Audio.Flush();
        sink.Peak.Should().BeApproximately(0.97f * volume / 7, 0.02f);
    }

    /// <summary>
    ///  Another size of a ROM or of memory is refused.
    /// </summary>
    [TestMethod]
    public void OtherSizesAreRefused()
    {
        byte[] rom = new byte[MacSe30Bus.RomSize];
        byte[] video = new byte[MacSe30Bus.VideoRomSize];
        byte[] transceiver = new byte[1024];
        ((Action)(() => _ = new MacSe30Bus(video, video, transceiver, Megabyte))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new MacSe30Bus(rom, rom, transceiver, Megabyte))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new MacSe30Bus(rom, video, transceiver, 3 * Megabyte)))
            .Should().Throw<ArgumentOutOfRangeException>().WithMessage("*1, 2, 4, 5, 8, 16, 32, 128 MB*");
    }

    /// <summary>
    ///  Apple's ROM finds as much memory as there is, in either bank.
    /// </summary>
    /// <param name="megabytes">The size of memory.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(8)]
    [DataRow(128)]
    public void RomFindsTheMemory(int megabytes)
    {
        const int MemoryTop = 0x108;
        MacSe30Machine machine = MacRoms.LoadSe30OrSkip(megabytes);
        machine.Run(8 * MacSe30Machine.ClocksPerSecond);
        machine.Processor.IsHalted.Should().BeFalse();
        Long(machine, MemoryTop).Should().Be((uint)megabytes * Megabyte);
    }

    /// <summary>
    ///  Apple's ROM starts the Finder of System 6.0.8 from a 1.4 MB disk, and the system has the keyboard and the mouse.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartsTheFinderFromAFloppy()
    {
        const int KeyLast = 0x184;
        const int PointerPlace = 0x830;
        const int ButtonState = 0x172;
        MacSe30Machine machine = MacRoms.LoadSe30OrSkip();
        machine.Bus.Drives.Internal.Insert(Disk35Disk.Load(HighDensityDisk()));
        StartsTheFinder(machine);

        foreach (char character in "Az9")
        {
            machine.Bus.Keyboard.Type(character).Should().BeTrue();
            bool isTyped = false;
            for (int i = 0; i < 20; i++)
            {
                machine.Run(MacSe30Machine.ClocksPerSecond / 100);
                isTyped |= machine.Bus.Ram[KeyLast + 1] == character;
            }

            isTyped.Should().BeTrue($"{character} is typed");
        }

        uint before = Long(machine, PointerPlace);
        machine.Bus.Mouse.Move(4, 3);
        RunTenth(machine);
        Long(machine, PointerPlace).Should().Be(before + 0x0003_0004);
        (machine.Bus.Ram[ButtonState] & 0x80).Should().NotBe(0);
        machine.Bus.Mouse.ButtonPressed = true;
        RunTenth(machine);
        (machine.Bus.Ram[ButtonState] & 0x80).Should().Be(0);
    }

    /// <summary>
    ///  Apple's ROM loads the driver from a hard disk on the SCSI port, and the Finder starts from the first of its two
    ///  volumes.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartsTheFinderFromAHardDisk()
    {
        MacSe30Machine machine = MacRoms.LoadSe30OrSkip();
        byte[] second = MacFormatter.Floppy("Second", kilobytes: 800);
        byte[] disk = MacScsiDriverSourceTests.DiskOfTwo(HighDensityDisk(), second);
        machine.Bus.HardDisks[0].Insert(new MemoryBlockDevice(disk, isReadOnly: false));
        StartsTheFinder(machine);
        MacScsiDriverSourceTests.MountedVolumes(machine.Bus.Ram).Should().HaveCount(2).And.EndWith("Second");
    }

    private static void StartsTheFinder(MacSe30Machine machine)
    {
        // The name of the program that runs, CurApName.
        const int ProgramName = 0x910;
        ulong end = machine.Clock + (60 * MacSe30Machine.ClocksPerSecond);
        while (!machine.Bus.Ram.Slice(ProgramName, 7).SequenceEqual("\u0006Finder"u8))
        {
            machine.Clock.Should().BeLessThan(end, "the Finder starts within a minute");
            RunTenth(machine);
        }

        machine.Run(5 * MacSe30Machine.ClocksPerSecond);
    }

    private static byte[] HighDensityDisk()
    {
        string path = MacRoms.Disk("system-6.0.8-1440k.img");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return File.ReadAllBytes(path);
    }

    private static uint Long(MacSe30Machine machine, int address) =>
        BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[address..]);

    private static void RunTenth(MacSe30Machine machine) => machine.Run(MacSe30Machine.ClocksPerSecond / 10);

    private static MacSe30Bus Create(int megabytes = 1) => new(
        Pattern(MacSe30Bus.RomSize),
        Pattern(MacSe30Bus.VideoRomSize),
        new byte[1024],
        megabytes * Megabyte);

    private static MacSe30Bus WithoutOverlay(int megabytes = 1)
    {
        MacSe30Bus bus = Create(megabytes);
        Write(bus, Via1 + PortA, 0x40);
        Write(bus, Via1 + DirectionA, 0x10);
        return bus;
    }

    private static byte[] Pattern(int size)
    {
        byte[] bytes = new byte[size];
        for (int i = 0; i < size; i++) { bytes[i] = (byte)i; }
        return bytes;
    }

    private static uint ReadLong(MacSe30Bus bus, uint address)
    {
        bus.Read(address, s_long, out uint value);
        return value;
    }

    private static byte Read(MacSe30Bus bus, uint address)
    {
        bus.Read(address, s_byte, out uint value);
        return (byte)(value >> 24);
    }

    private static void Write(MacSe30Bus bus, uint address, byte value) =>
        bus.Write(address, s_byte, (uint)value << 24);
}
