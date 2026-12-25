// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Msx;

/// <summary>
///  Spectravideo's SVI-707 disk controller, on the expansion bus: an FD1793, a latch and 16K of ROM with Disk BASIC and
///  MSX-DOS's routines, here National's.
/// </summary>
/// <remarks>
///  <para>
///   Designed from schematic STM-707-001 and the <i>I/O Mapping of MSX Drive</i> table in Spectravideo's <i>SVI-728
///   Service &amp; Technical Manual</i> (PDF pages 279 and 63). A 74LS133 decodes the registers in the ROM's last bytes:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$7FB8</c>-<c>$7FBB</c>: the chip's status or command, track, sector and data.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FBC</c>, and <c>$7FBD</c>: read, bit 7 is INTRQ and bit 6 is 0 while the chip asks for a byte. Written, the
///     latch, which a reset clears: bits 0 and 1 select a drive, bit 2 the side and bit 3 runs the motors.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FBE</c> and <c>$7FBF</c> change between this ROM and a CP/M boot ROM, which isn't here, so they do nothing.
///    </description>
///   </item>
///  </list>
///  <para>
///   The chip is wired for double density, with its READY and HLT true, and neither of its requests interrupts the Z80.
///   Status bits 5 and 4 are a jumper for two drives and an open input. Here they read 1, as the unconnected bits do.
///  </para>
///  <para>
///   No dump of the SVI-707's own ROM was found. National's FS-CF351 has the same registers with the same bits, by its
///   ROM's code, so that ROM runs here, with the 3½-inch drives it is for. The SVI-707 leaves A14 and A15 open, which
///   repeats everything in each of the slot's 16K pages. National's ROM uses the registers at <c>$BFB8</c> too, but the
///   BIOS would find the ROM at both <c>$4000</c> and <c>$8000</c> and start it twice, with four drives and 3K less
///   memory. So here the registers repeat and the ROM is at <c>$4000</c>-<c>$7FFF</c> alone.
///  </para>
/// </remarks>
public sealed class MsxDiskInterface
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int RomSize = 0x4000;

    // The ROM's page, and the registers' place in each page.
    private const int Page = 0x4000;
    private const int Registers = 0x3FB8;
    private const byte SideBit = 0x04;
    private const byte MotorBit = 0x08;

    private readonly byte[] _rom;

    /// <summary>
    ///  Creates the interface with its ROM and two empty drives.
    /// </summary>
    /// <param name="rom">The ROM, 16K.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    public MsxDiskInterface(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"A disk interface's ROM is 16K, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
        Drives =
        [
            new(Chip, 0, Info(0)) { DskFormat = StDiskFormat.Name },
            new(Chip, 1, Info(1)) { DskFormat = StDiskFormat.Name }
        ];

        Reset();
    }

    /// <summary>
    ///  Gets the disk controller chip.
    /// </summary>
    public WesternDigitalFloppyDiskController Chip { get; } =
        new(MsxTiming.ClockHertz, wd179x: true, readyTied: true);

    /// <summary>
    ///  Gets the two drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the latch's last value.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets whether the interface answers an address, for its ROM or a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    public static bool Answers(ushort address) => (address & 0xC000) == Page || IsRegister(address);

    /// <summary>
    ///  Gets whether an address is a register's, not the ROM's.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsRegister(ushort address) => (address & 0x3FF8) == Registers;

    /// <summary>
    ///  Reads the interface.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Read(ushort address) => !IsRegister(address)
        ? RomByte(address)
        : (address & 4) == 0 ? Chip.Read(address & 3) : Status(address);

    /// <summary>
    ///  Reads the interface for a debugger, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => !IsRegister(address)
        ? RomByte(address)
        : (address & 4) == 0 ? Chip.Peek(address & 3) : Status(address);

    /// <summary>
    ///  Writes one of the registers; the ROM takes no write.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Write(ushort address, byte value)
    {
        if (!IsRegister(address)) { return; }
        if ((address & 4) == 0) { Chip.Write(address & 3, value); }
        else if ((address & 2) == 0) { Latch(value); }
    }

    /// <summary>
    ///  Clears the latch and resets the chip.
    /// </summary>
    internal void Reset()
    {
        Latch(0);
        Chip.Reset();
    }

    private static DeviceInfo Info(int drive) => new()
    {
        Name = $"Drive {(char)('A' + drive)}",
        ShortName = $"{(char)('A' + drive)}",
        Description = "3½-inch floppy drive",
        FloppySize = FloppySize.Inch35,
        Controller = "FD1793 in slot 3",
        Formats = ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "imd", "dmk", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 80,
        Sides = 2
    };

    private byte RomByte(ushort address) =>
        Answers(address) ? _rom[address & (RomSize - 1)] : (byte)0xFF;

    private byte Status(ushort address) => (address & 2) != 0
        ? (byte)0xFF
        : (byte)(0x3F | (Chip.InterruptRequest ? 0x80 : 0) | (Chip.DataRequest ? 0 : 0x40));

    // With both drives selected their outputs would meet on one line; here the first is.
    private void Latch(byte value)
    {
        Control = value;
        int drive = (value & 1) != 0 ? 0 : (value & 2) != 0 ? 1 : -1;
        Chip.Control(drive, (value & SideBit) != 0 ? 1 : 0, (value & MotorBit) != 0, doubleDensity: true);
    }
}
