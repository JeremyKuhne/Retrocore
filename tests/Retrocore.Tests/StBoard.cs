// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  An Atari ST board with a synthetic ROM, used a bus cycle at a time in supervisor mode, and a disk for it.
/// </summary>
internal static class StBoard
{
    /// <summary>
    ///  The bytes in a sector.
    /// </summary>
    public const int SectorSize = 512;

    private const int Cylinders = 80;
    private const int SectorsPerTrack = 9;

    /// <summary>
    ///  Makes the board. Its ROM's words are their own numbers, and the keyboard's traps at once.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="ramSize">The size of its memory, in bytes.</param>
    /// <returns>The board.</returns>
    public static StBus Create(StMonitor monitor = StMonitor.Color, int ramSize = 0x10_0000) =>
        new(StModel.St, Rom(), new byte[StKeyboard.RomSize], monitor, ramSize);

    /// <summary>
    ///  Makes a Mega ST's board, with the same ROMs, and sets up its memory.
    /// </summary>
    /// <returns>The board.</returns>
    public static StBus CreateMega()
    {
        // Two banks of 2 MB, of which this has the first.
        StBus bus = new(StModel.MegaSt, Rom(), new byte[StKeyboard.RomSize]);
        bus.WriteByte(0xFF_8001, 0xA);
        return bus;
    }

    /// <summary>
    ///  Makes a STacy's board, with the same ROMs, and sets up its 1 MB of memory.
    /// </summary>
    /// <param name="monitor">The monitor: its panel's, or one on its port.</param>
    /// <returns>The board.</returns>
    public static StBus CreateStacy(StMonitor monitor = StMonitor.Monochrome)
    {
        // Two banks of 512 KB.
        StBus bus = new(StModel.Stacy, Rom(), new byte[StKeyboard.RomSize], monitor);
        bus.WriteByte(0xFF_8001, 0x5);
        return bus;
    }

    /// <summary>
    ///  Makes an STE's board, with the same keyboard's ROM and one of its own size, and sets up its memory.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <returns>The board.</returns>
    public static StBus CreateSte(StMonitor monitor = StMonitor.Color)
    {
        // Two banks of 512 KB.
        StBus bus = new(StModel.Ste, Rom(StModel.SteRomSize), new byte[StKeyboard.RomSize], monitor);
        bus.WriteByte(0xFF_8001, 0x5);
        return bus;
    }

    /// <summary>
    ///  Makes a Mega STE's board, as <see cref="CreateSte"/> does, with 2 MB.
    /// </summary>
    /// <returns>The board.</returns>
    public static StBus CreateMegaSte()
    {
        StBus bus = new(StModel.MegaSte, Rom(StModel.SteRomSize), new byte[StKeyboard.RomSize]);
        bus.WriteByte(0xFF_8001, 0xA);
        return bus;
    }

    /// <summary>
    ///  Makes a ROM: each word is its number.
    /// </summary>
    /// <param name="size">Its size, in bytes.</param>
    /// <returns>The ROM.</returns>
    public static byte[] Rom(int size = StModel.RomSize)
    {
        byte[] rom = new byte[size];
        for (int i = 0; i < rom.Length; i += 2)
        {
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(i), (ushort)(i / 2));
        }

        return rom;
    }

    /// <summary>
    ///  Writes a word, which the board must acknowledge.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The word.</param>
    public static void WriteWord(this StBus bus, uint address, int value) =>
        bus.Write(address, Access(M68000DataStrobes.Word), (ushort)value).Ending.Should().NotBe(BusEnding.BusError);

    /// <summary>
    ///  Writes a byte, which the board must acknowledge.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public static void WriteByte(this StBus bus, uint address, int value) =>
        bus.Write(address, Access(Strobe(address)), (ushort)(value | (value << 8))).Ending
            .Should().NotBe(BusEnding.BusError);

    /// <summary>
    ///  Reads a word.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="address">The address.</param>
    /// <returns>The word.</returns>
    public static int ReadWord(this StBus bus, uint address)
    {
        bus.Read(address, Access(M68000DataStrobes.Word), out ushort value).Ending.Should().NotBe(BusEnding.BusError);
        return value;
    }

    /// <summary>
    ///  Reads a byte.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public static int ReadByte(this StBus bus, uint address)
    {
        bus.Read(address, Access(Strobe(address)), out ushort value).Ending.Should().NotBe(BusEnding.BusError);
        return (address & 1) == 0 ? value >> 8 : value & 0xFF;
    }

    /// <summary>
    ///  Runs the board to the slot at a place in a line of the frame it is in, or the next one's if that has passed.
    /// </summary>
    /// <param name="bus">The board.</param>
    /// <param name="line">The line.</param>
    /// <param name="position">The clock in the line, a multiple of 4: the slot there is the next to run.</param>
    public static void RunToBeam(this StBus bus, int line, int position = 0)
    {
        do { bus.RunTo(bus.Glue.NextSlot); }
        while (bus.Glue.Line != line || bus.Glue.Position != position);
    }

    /// <summary>
    ///  Makes a disk of 80 tracks of 9 sectors on both sides, as the ST formats one.
    /// </summary>
    /// <param name="image">Its sectors in order, side 0 of a track before side 1.</param>
    /// <returns>The disk.</returns>
    public static FloppyDisk Disk(byte[] image)
    {
        FloppyDisk disk = new();
        int offset = 0;
        for (int track = 0; track < Cylinders * 2; track++)
        {
            for (int sector = 1; sector <= SectorsPerTrack; sector++, offset += SectorSize)
            {
                ReadOnlySpan<byte> data = image.AsSpan(offset, SectorSize);
                byte side = (byte)(track & 1);
                disk.Add(track >> 1, side, new((byte)(track >> 1), side, (byte)sector, data, doubleDensity: true));
            }
        }

        return disk;
    }

    /// <summary>
    ///  Makes the image of a formatted disk with one file, <c>HELLO.TXT</c>, which holds 5 bytes.
    /// </summary>
    /// <returns>The image, 720 KB.</returns>
    public static byte[] FormattedImage()
    {
        const int FirstTable = SectorSize;
        const int SecondTable = 4 * SectorSize;
        const int Root = 7 * SectorSize;
        const int FirstCluster = 14 * SectorSize;
        byte[] image = new byte[Cylinders * 2 * SectorsPerTrack * SectorSize];

        // The boot sector's parameters: a serial number, 512-byte sectors, 2 to a cluster, 1 reserved, 2 tables, 112
        // files, 1,440 sectors, media $F9, 3 sectors to a table, 9 to a track and 2 sides.
        byte[] parameters = [1, 2, 3, 0, 2, 2, 1, 0, 2, 112, 0, 0xA0, 5, 0xF9, 3, 0, 9, 0, 2, 0];
        parameters.CopyTo(image, 8);
        byte[] table = [0xF9, 0xFF, 0xFF, 0xFF, 0x0F];
        table.CopyTo(image, FirstTable);
        table.CopyTo(image, SecondTable);
        "HELLO   TXT"u8.CopyTo(image.AsSpan(Root));
        image[Root + 26] = 2;
        image[Root + 28] = 5;
        "Hi ST"u8.CopyTo(image.AsSpan(FirstCluster));
        return image;
    }

    private static M68000DataStrobes Strobe(uint address) =>
        (address & 1) == 0 ? M68000DataStrobes.Upper : M68000DataStrobes.Lower;

    private static M68000BusAccess Access(M68000DataStrobes strobes) =>
        new(M68000FunctionCode.SupervisorData, strobes);
}
