// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

// The drivers that only the Macintosh Classic's ROM has.
internal sealed partial class MacManagerCalls
{
    private const int ScreenDriver = -52;
    private const int RomDiskDriver = -53;

    // The errors for a call that a driver doesn't know: controlErr and statusErr.
    private const int ControlError = -17;
    private const int StatusError = -18;

    /// <summary>
    ///  Sets the brightness and keeps it in the clock chip, turns the screen driver's line off and on, and asks for both.
    /// </summary>
    public void UseBrightness()
    {
        const int GiveBrightness = 0x5301, GiveLine = 0x5302;
        const int Set = 0x4301, Keep = 0x4302, LineOn = 0x4303, LineOff = 0x4304;
        const int ReadSettings = 0xA051;
        Open(".Screen").Should().Be((0, ScreenDriver));
        uint answer = _calls.Bytes(new byte[8]);
        Control(ScreenDriver, Set, 200).Should().Be(0);
        Status(ScreenDriver, GiveBrightness, answer).Should().Be(0);
        _calls.At(answer).Should().Be(200);
        Control(ScreenDriver, Keep).Should().Be(0);
        uint kept = _calls.Bytes(new byte[2]);
        _calls.Registers(ReadSettings, kept, 1 << 16 | 0x80);
        _calls.BytesAt(kept, 1).Should().Equal(200);

        Control(ScreenDriver, LineOff).Should().Be(0);
        Status(ScreenDriver, GiveLine, answer).Should().Be(0);
        _calls.At(answer).Should().Be(255);
        Control(ScreenDriver, LineOn).Should().Be(0);
        Status(ScreenDriver, GiveLine, answer).Should().Be(0);
        _calls.At(answer).Should().Be(0);

        Control(ScreenDriver, 2).Should().Be(ControlError);
        Status(ScreenDriver, 2, answer).Should().Be(StatusError);
    }

    /// <summary>
    ///  Reads the whole disk in the ROM, and asks its driver for all that it tells of it.
    /// </summary>
    /// <returns>The disk's bytes, or null without one.</returns>
    public byte[]? UseRomDisk()
    {
        const int DriveQueue = 0x308;
        const int Blocks = 32;
        const int GiveOpened = 0x4544;
        uint answer = _calls.Bytes(new byte[32]);
        uint entry = _calls.LongAt(DriveQueue + 2);
        while (entry != 0 && _calls.At(entry + 8) != RomDiskDriver) { entry = _calls.LongAt(entry); }
        if (entry == 0) { return null; }
        int drive = _calls.At(entry + 6);
        int count = (ushort)_calls.At(entry + 12);

        foreach (int code in (int[])[7, 21, 22, 23]) { Control(RomDiskDriver, code, [0, 0], drive); }
        Status(RomDiskDriver, 8, answer, drive).Should().Be(0);
        Status(RomDiskDriver, GiveOpened, answer, drive).Should().Be(0);
        uint formats = _calls.Bytes(new byte[8]);
        Status(RomDiskDriver, 6, answer, drive, [1, Hi(formats), Lo(formats)]).Should().Be(0);
        _calls.LongAt(formats).Should().Be((uint)count);
        Drive("KillIO", RomDiskDriver).Should().Be(ControlError);
        Control(RomDiskDriver, 100).Should().Be(ControlError);
        Status(RomDiskDriver, 100, answer).Should().Be(StatusError);

        byte[] disk = new byte[count * DiskCopyImage.SectorSize];
        uint buffer = _calls.Bytes(new byte[Blocks * DiskCopyImage.SectorSize]);
        for (int block = 0; block < count; block += Blocks)
        {
            int bytes = Math.Min(Blocks, count - block) * DiskCopyImage.SectorSize;
            uint position = (uint)(block * DiskCopyImage.SectorSize);
            Drive("Read", RomDiskDriver, buffer, bytes, position, drive).Should().Be(0);
            _calls.BytesAt(buffer, bytes).CopyTo(disk, (int)position);
        }

        Drive("Write", RomDiskDriver, buffer, DiskCopyImage.SectorSize, 0, drive).Should().NotBe(0, "it is in the ROM");
        return disk;
    }

    /// <summary>
    ///  Makes the digest of a server's program, as the ROM checks one before the computer runs it.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>The digest's 16 bytes.</returns>
    public byte[] MakeDigest(ReadOnlySpan<byte> program)
    {
        const int DigestBytes = 16;

        // The tables take 32 KB of the program's zone, which has room for them with this limit.
        System("SetApplLimit", 0x5_F000);
        System("SetZone", _calls.LongAt(ApplZone));
        System("MaxApplZone");
        uint copies = _calls.Bytes(new byte[4]);
        uint digest = _calls.Bytes(new byte[DigestBytes]);

        // C pushes the last argument first, and the caller takes them off again.
        const int AddToStack = 0x4FEF;
        uint tables = checker.AddressOf("FindHashTables::HashTables");
        uint[] arguments = [(uint)program.Length, digest, _calls.Bytes(program), copies, tables];
        List<int> code = [];
        foreach (uint argument in arguments) { code.AddRange([0x2F3C, Hi(argument), Lo(argument)]); }
        uint routine = checker.AddressOf("MakeDigest");
        code.AddRange([0x4EB9, Hi(routine), Lo(routine), AddToStack, 4 * arguments.Length]);
        _calls.Code([.. code]);
        return _calls.BytesAt(digest, DigestBytes);
    }
}
