// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A ProFile on the Lisa's parallel port: the handshakes and strobes the boot ROM's driver makes through the VIAs, the
///  block's tags before its data, and a boot from the drive.
/// </summary>
[TestClass]
public class LisaProFileTests
{
    private static readonly M68000BusAccess s_lower = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);

    // Parallel port VIA registers, eight bytes apart from $FCD900, and the keyboard VIA's, two apart from $FCDD80.
    private const byte PortB = 0;
    private const byte PortAStrobed = 1;
    private const byte DirectionB = 2;
    private const byte DirectionA = 3;
    private const byte Control = 12;
    private const byte PortA = 15;

    // Where the boot ROM puts a boot block's data and starts it, and the tag word that marks it bootable.
    private const uint BootEntry = 0x02_0000;
    private const int BootMarkTag = 4;

    /// <summary>
    ///  The boot ROM's read of a block through the port: a handshake answered 1 takes the six command bytes, a second
    ///  answered 2 reads the block, and the Lisa takes the four status bytes, the 20 tags and the 512 data bytes, one
    ///  for each CA2 pulse; BSY/ is low on PB1 and CA1 while the drive answers and while it reads the block.
    /// </summary>
    [TestMethod]
    public void ReadsABlockWithItsTagsFirst()
    {
        (LisaBus bus, TaggedBlockDevice image) = Connected();
        byte[] tags = [.. Enumerable.Range(0xA0, 20).Select(i => (byte)i)];
        byte[] data = [.. Enumerable.Range(0, 512).Select(i => (byte)(i * 7))];
        image.WriteTags(5, tags);
        image.WriteBlock(5, data);

        const byte idle = LisaProFilePort.BusyLine | LisaProFilePort.DriveWrites | LisaProFilePort.CommandLine;
        (Read(bus, PortB) & 0x1F).Should().Be(idle, "OCD is low while connected and BSY/ high while idle");
        ReadBlock(bus, 5).Should().Equal([0, 0, 0, 0, .. tags, .. data]);
    }

    /// <summary>
    ///  A write takes the 20 tags, then the 512 data bytes, and the drive writes both at the third handshake.
    /// </summary>
    [TestMethod]
    public void WritesABlockWithItsTagsFirst()
    {
        (LisaBus bus, TaggedBlockDevice image) = Connected();
        Handshake(bus, ProFileDrive.ReadyForCommand);
        foreach (byte value in (ReadOnlySpan<byte>)[0x01, 0x00, 0x01, 0x02, 0x0A, 0x03])
        {
            Write(bus, PortAStrobed, value);
        }

        Handshake(bus, ProFileDrive.WriteResponse);
        for (int i = 0; i < 20 + 512; i++) { Write(bus, PortAStrobed, (byte)(i + 1)); }

        Handshake(bus, ProFileDrive.WriteDataResponse);
        byte[] tags = new byte[20];
        byte[] data = new byte[512];
        image.ReadTags(0x102, tags);
        image.ReadBlock(0x102, data);
        tags.Should().Equal(Enumerable.Range(1, 20).Select(i => (byte)i));
        data.Should().Equal(Enumerable.Range(21, 512).Select(i => (byte)i));
    }

    /// <summary>
    ///  CA2 in handshake mode strobes the drive on each access to register 1 as pulse mode does, and so does a PCR
    ///  write that raises CA2 from manual low to manual high; register 15 never strobes.
    /// </summary>
    [TestMethod]
    public void OtherStrobes()
    {
        (LisaBus bus, TaggedBlockDevice image) = Connected();
        image.WriteTags(1, [.. Enumerable.Range(1, 20).Select(i => (byte)i)]);
        Handshake(bus, ProFileDrive.ReadyForCommand);
        foreach (byte value in (ReadOnlySpan<byte>)[0x00, 0x00, 0x00, 0x01, 0x0A, 0x03])
        {
            Write(bus, PortAStrobed, value);
        }

        Handshake(bus, ProFileDrive.ReadResponse);
        Write(bus, Control, 0x69); // CA2 handshake output
        Read(bus, PortA).Should().Be(0, "register 15 reads the first status byte without taking it");
        Read(bus, PortA).Should().Be(0);
        for (int i = 0; i < 4; i++) { Read(bus, PortAStrobed).Should().Be(0); }

        Read(bus, PortAStrobed).Should().Be(1);
        Write(bus, Control, 0x6D); // CA2 manual low
        Read(bus, PortA).Should().Be(2);
        Write(bus, Control, 0x6F); // CA2 manual high: a strobe
        Read(bus, PortA).Should().Be(3);
        Write(bus, Control, 0x6F); // already high: none
        Read(bus, PortA).Should().Be(3);
    }

    /// <summary>
    ///  An Apple II or III host takes a block's data before its tags, and the drive keeps the tags of a tagged image in
    ///  that order too; an image without tags reads them as zeros after its data.
    /// </summary>
    [TestMethod]
    public void TheAppleOrderPutsTheTagsAfterTheData()
    {
        ProFileDrive drive = new("profile", "ProFile", "card", () => 0, activityTime: 1);
        TaggedBlockDevice image = new(4, 20);
        drive.Insert(image, "test", "raw");
        Exchange(drive, ProFileDrive.ReadyForCommand, [0x01, 0x00, 0x00, 0x02, 0x0A, 0x03]);
        Exchange(drive, ProFileDrive.WriteResponse, [.. Enumerable.Range(0, 532).Select(i => (byte)i)]);
        Exchange(drive, ProFileDrive.WriteDataResponse, []);

        byte[] data = new byte[512];
        byte[] tags = new byte[20];
        image.ReadBlock(2, data);
        image.ReadTags(2, tags);
        data.Should().Equal(Enumerable.Range(0, 512).Select(i => (byte)i));
        tags.Should().Equal(Enumerable.Range(512, 20).Select(i => (byte)i));

        byte[] plain = [.. Enumerable.Range(0, 2048).Select(i => (byte)(i + 1))];
        drive.Insert(new MemoryBlockDevice(plain, isReadOnly: false), "plain", "po");
        Exchange(drive, ProFileDrive.ReadyForCommand, [0x00, 0x00, 0x00, 0x01, 0x0A, 0x03]);
        Exchange(drive, ProFileDrive.ReadResponse, []);
        byte[] block = new byte[4 + 532];
        for (int i = 0; i < block.Length; i++) { block[i] = drive.ReadData(); }
        block.Should().Equal([0, 0, 0, 0, .. plain.AsSpan(512, 512), .. new byte[20]]);
    }

    /// <summary>
    ///  Given its clock's rate, the drive keeps BSY up after the acknowledgement for its seek, half a revolution and a
    ///  sector (16 a track at 3,600 rpm): a block on track 0 takes 8.33 + 1.04 ms, a block one track out (64 blocks
    ///  on) adds a track's seek, the 5 MB drive's 180 ms average times 3 over its 152 tracks, and the identification
    ///  block takes only the sector's time. A handshake begun while it works is answered once it is done.
    /// </summary>
    [TestMethod]
    public void BlocksTakeTheDrivesTime()
    {
        long now = 0;
        const long Second = 1_000_000;
        ProFileDrive drive = new("profile", "ProFile", "card", () => now, activityTime: 1, ticksPerSecond: Second);
        drive.Insert(new TaggedBlockDevice(9728, 20), "test", "raw");

        long ReadTime(uint block)
        {
            byte[] command = [0x00, (byte)(block >> 16), (byte)(block >> 8), (byte)block, 0x0A, 0x03];
            Exchange(drive, ProFileDrive.ReadyForCommand, command);
            Exchange(drive, ProFileDrive.ReadResponse, []);
            drive.Busy.Should().BeTrue();
            long ready = drive.ReadyTime ?? 0;
            now = ready - 1;
            drive.Busy.Should().BeTrue();
            now = ready;
            drive.Busy.Should().BeFalse();
            drive.ReadyTime.Should().Be(ready, "only settling ends the work");
            drive.Settle();
            drive.ReadyTime.Should().BeNull();
            return ready;
        }

        long start = now;
        ReadTime(5).Should().Be(start + 8_333 + 1_041);
        start = now;
        ReadTime(64).Should().Be(start + (180_000 * 3 / 152) + 8_333 + 1_041);
        start = now;
        ReadTime(ProFileDrive.IdentificationBlock).Should().Be(start + 1_041);

        Exchange(drive, ProFileDrive.ReadyForCommand, [0x00, 0x00, 0x00, 0x00, 0x0A, 0x03]);
        Exchange(drive, ProFileDrive.ReadResponse, []);
        drive.SetCommand(high: true);
        drive.Busy.Should().BeTrue();
        now = drive.ReadyTime ?? 0;
        drive.ReadData().Should().Be(ProFileDrive.ReadyForCommand, "a handshake is answered once the block is done");
    }

    /// <summary>
    ///  The drive sends its identification block as it is, so the Lisa finds its name at the start of the tags.
    /// </summary>
    [TestMethod]
    public void TheIdentificationBlockStartsTheBlock()
    {
        (LisaBus bus, _) = Connected();
        byte[] block = ReadBlock(bus, ProFileDrive.IdentificationBlock);
        block.AsSpan(4, 13).ToArray().Should().Equal("PROFILE      "u8.ToArray());
        block.AsSpan(4 + 18, 3).ToArray().Should().Equal(0x00, 0x02, 0x00);
    }

    /// <summary>
    ///  With no image the cable reads open (OCD high) and BSY/ stays high; CRES/ low on the keyboard VIA's PB7 holds
    ///  the drive in reset, so a handshake gets no answer until it goes high, and a bus reset resets the drive.
    /// </summary>
    [TestMethod]
    public void OpenCableAndReset()
    {
        LisaBus open = MappedBus();
        const int lines = LisaProFilePort.OpenCableDetect | LisaProFilePort.BusyLine;
        (Read(open, PortB) & lines).Should().Be(lines, "nothing is connected: the cable reads open and BSY/ high");

        (LisaBus bus, _) = Connected();
        WriteKeyboard(bus, PortB, 0x00);
        Write(bus, PortB, LisaProFilePort.DriveWrites);
        (Read(bus, PortB) & LisaProFilePort.BusyLine).Should().NotBe(0, "the drive is held in reset");

        WriteKeyboard(bus, PortB, LisaProFilePort.ResetLine);
        (Read(bus, PortB) & LisaProFilePort.BusyLine).Should().Be(0, "out of reset, the drive answers CMD/");
        Read(bus, PortA).Should().Be(ProFileDrive.ReadyForCommand);

        bus.Reset();
        bus.ProFile.Drive.Busy.Should().BeFalse();
        bus.ProFile.Drive.CommandLine.Should().BeFalse("the reset VIAs leave CMD/ an input, pulled high");
    }

    /// <summary>
    ///  The boot ROM, finding no floppy, reads block 0 of the ProFile and starts the boot block, whose tags carry
    ///  <c>$AAAA</c> at offset 4, at <c>$20000</c>, where it loaded the block's data.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void TheBootRomBootsFromTheProFile()
    {
        LisaMachine machine = LisaRoms.CreateMachineOrSkip();
        TaggedBlockDevice image = new(9728, 20);
        byte[] tags = new byte[20];
        tags[BootMarkTag] = 0xAA;
        tags[BootMarkTag + 1] = 0xAA;
        image.WriteTags(0, tags);
        byte[] program = new byte[512];
        ((ReadOnlySpan<byte>)[0x70, 0x42, 0x60, 0xFE]).CopyTo(program); // MOVEQ #$42,D0; BRA *
        image.WriteBlock(0, program);
        machine.Bus.ProFile.Drive.Insert(image, "boot", "raw");

        LisaRoms.RunUntil(machine, BootEntry, seconds: 40).Should().BeTrue("the boot ROM starts the boot block");
        LisaRoms.RunUntil(machine, BootEntry + 2, seconds: 41).Should().BeTrue();
        (machine.Processor.Registers.D0 & 0xFF).Should().Be(0x42);
    }

    private static LisaBus MappedBus()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        byte[] floppyState = LisaVideoProms.IdleFloppyState;
        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, floppyState);
        bus.Mmu.WriteOrigin(126, 0);
        bus.Mmu.WriteLimit(126, 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }

    // A bus with a 512-block ProFile, its VIAs set as the boot ROM sets them: CRES/ high, CA2 pulsing on port A's
    // strobed register, PB2-PB4 out with DEN/ low and CMD/ and DR/W/ high.
    private static (LisaBus Bus, TaggedBlockDevice Image) Connected()
    {
        LisaBus bus = MappedBus();
        TaggedBlockDevice image = new(0x200, 20);
        bus.ProFile.Drive.Insert(image, "test", "raw");
        WriteKeyboard(bus, DirectionB, LisaProFilePort.ResetLine);
        WriteKeyboard(bus, PortB, LisaProFilePort.ResetLine);
        Write(bus, Control, 0x6B);
        Write(bus, PortB, LisaProFilePort.DriveWrites | LisaProFilePort.CommandLine);
        Write(bus, DirectionB, 0x1C);
        return (bus, image);
    }

    // Reads a block as the boot ROM does: status, tags and data.
    private static byte[] ReadBlock(LisaBus bus, uint block)
    {
        Handshake(bus, ProFileDrive.ReadyForCommand);
        foreach (byte value in (ReadOnlySpan<byte>)[0x00, (byte)(block >> 16), (byte)(block >> 8), (byte)block, 0x0A, 0x03])
        {
            Write(bus, PortAStrobed, value);
        }

        Handshake(bus, ProFileDrive.ReadResponse);
        byte[] result = new byte[4 + 20 + 512];
        for (int i = 0; i < result.Length; i++) { result[i] = Read(bus, PortAStrobed); }
        return result;
    }

    // A handshake as the boot ROM makes it: CMD/ low, the response read from port A without a strobe, then DR/W/ low,
    // $55 on port A and CMD/ high, waiting for BSY/ each way. It leaves port A in with DR/W/ high to read, or out with
    // DR/W/ low for a response that takes bytes.
    private static void Handshake(LisaBus bus, byte response)
    {
        Write(bus, DirectionA, 0x00);
        Write(bus, PortB, LisaProFilePort.DriveWrites);
        (Read(bus, PortB) & LisaProFilePort.BusyLine).Should().Be(0);
        bus.ParallelVia.CA1.Should().BeFalse();
        Read(bus, PortA).Should().Be(response);

        Write(bus, PortB, 0x00);
        Write(bus, DirectionA, 0xFF);
        Write(bus, PortA, 0x55);
        Write(bus, PortB, LisaProFilePort.CommandLine);
        if (response is ProFileDrive.ReadResponse or ProFileDrive.WriteDataResponse)
        {
            // BSY/ stays low while the drive reaches the block, and rises, with CA1, on the first VIA cycle at or
            // after it is done, with no access to the VIA, also when the bus first runs to a time between VIA cycles
            // and the debugger peeks at the VIA there.
            (Read(bus, PortB) & LisaProFilePort.BusyLine).Should().Be(0);
            bus.ProFile.Drive.ReadyTime.Should().NotBeNull();
            long ready = bus.ProFile.Drive.ReadyTime ?? 0;
            bus.RunTo((ulong)ready - 1);
            bus.ParallelVia.CA1.Should().BeFalse();
            bus.RunTo((ulong)ready);
            bus.Peek(0xFC_D901, supervisor: true);
            bus.RunTo((ulong)ready + LisaBus.ClocksPerViaCycle - 1);
            bus.ParallelVia.CA1.Should().BeTrue();
        }

        (Read(bus, PortB) & LisaProFilePort.BusyLine).Should().NotBe(0);
        bus.ParallelVia.CA1.Should().BeTrue();

        if (response is ProFileDrive.ReadyForCommand or ProFileDrive.WriteResponse)
        {
            return;
        }

        Write(bus, DirectionA, 0x00);
        Write(bus, PortB, LisaProFilePort.DriveWrites | LisaProFilePort.CommandLine);
    }

    // A handshake at the drive itself, then the bytes the host writes after it.
    private static void Exchange(ProFileDrive drive, byte response, byte[] then)
    {
        drive.SetCommand(high: true);
        drive.ReadData().Should().Be(response);
        drive.WriteData(ProFileDrive.Acknowledge);
        drive.SetCommand(high: false);
        foreach (byte value in then)
        {
            drive.WriteData(value);
        }
    }

    private static byte Read(LisaBus bus, byte register)
    {
        bus.Read(0xFC_D900 + (register * 8u), s_lower, out ushort value).Ending.Should().Be(BusEnding.Peripheral);
        return (byte)value;
    }

    // Once the bus has run, an access waits for the E clock, so only how it ends is checked.
    private static void Write(LisaBus bus, byte register, byte value) =>
        bus.Write(0xFC_D900 + (register * 8u), s_lower, value).Ending.Should().Be(BusEnding.Peripheral);

    private static void WriteKeyboard(LisaBus bus, byte register, byte value) =>
        bus.Write(0xFC_DD80 + (register * 2u), s_lower, value).Ending.Should().Be(BusEnding.Peripheral);
}
