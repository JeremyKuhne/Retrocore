// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's disk interface, with 16K of ROM that has Disk BASIC and MSX-DOS's routines: Spectravideo's SVI-707 on the
///  expansion bus, an FD1793 and a latch, here with National's ROM, or the one inside the NMS 8250.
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
///  <para>
///   The NMS 8250's own (<see cref="MsxModel.Nms8250"/>), from its service manual's schematics (PDF pages 23 and 24), is a
///   WD2793 whose READY the drive gives. IC128 and IC126 decode the last eight bytes of each 16K page of slot 3-3:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$7FF8</c>-<c>$7FFB</c>: the chip.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FFC</c>: bit 0 is the side, which reads back.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FFD</c>, which reads back too: bit 7 runs the motors and bits 0 and 1 select a drive. 0 is the first, which
///     is selected only while its motor runs, and 1 the second.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FFF</c>, read: bit 7 is 0 while the chip asks for a byte and bit 6 is 0 for INTRQ.
///    </description>
///   </item>
///  </list>
///  <para>
///   A reset clears both latches. The ROM shows in page 1 alone. The board has a
///   connector for each of two drives, which are both fitted here.
///  </para>
/// </remarks>
public sealed class MsxDiskInterface : IMsxDiskInterface
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int RomSize = 0x4000;

    // The ROM's page, and the registers' place in each page.
    private const int Page = 0x4000;
    private const int SviRegisters = 0x3FB8;
    private const int NmsRegisters = 0x3FF8;
    private const byte SideBit = 0x04;
    private const byte MotorBit = 0x08;

    // The NMS 8250's latch at $7FFD.
    private const byte NmsMotorBit = 0x80;

    private readonly byte[] _rom;
    private readonly bool _nms;
    private readonly int _registers;

    // The NMS 8250's latch at $7FFC.
    private byte _side;

    /// <summary>
    ///  Creates the interface with its ROM and two empty drives.
    /// </summary>
    /// <param name="rom">The ROM, 16K.</param>
    /// <param name="model">The MSX it is in: the SVI-728, the CX5M, or the NMS 8250, whose own it is.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    public MsxDiskInterface(ReadOnlySpan<byte> rom, MsxModel model = MsxModel.Svi728)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"A disk interface's ROM is 16K, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
        _nms = model == MsxModel.Nms8250;
        _registers = _nms ? NmsRegisters : SviRegisters;
        Chip = new(MsxTiming.ClockHertz, wd179x: true, readyTied: !_nms);
        Drives =
        [
            new(Chip, 0, Info(0, model)) { DskFormat = StDiskFormat.Name },
            new(Chip, 1, Info(1, model)) { DskFormat = StDiskFormat.Name }
        ];

        Reset();
    }

    /// <summary>
    ///  Gets the disk controller chip.
    /// </summary>
    public WesternDigitalFloppyDiskController Chip { get; }

    /// <summary>
    ///  Gets the two drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the last value of the latch that selects the drive.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets whether the interface answers an address, for its ROM or a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    public bool Answers(ushort address) => (address & 0xC000) == Page || IsRegister(address);

    /// <summary>
    ///  Gets whether an address is a register's, not the ROM's.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public bool IsRegister(ushort address) => (address & 0x3FF8) == _registers;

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
        else if (!_nms && (address & 2) == 0) { Latch(value); }
        else if (_nms && (address & 3) < 2) { NmsLatch(address & 1, value); }
    }

    /// <inheritdoc/>
    public void Tick() => Chip.Tick();

    /// <inheritdoc/>
    public void Reset()
    {
        _side = 0;
        if (_nms) { NmsLatch(1, 0); }
        else { Latch(0); }
        Chip.Reset();
    }

    private static DeviceInfo Info(int drive, MsxModel model) => new()
    {
        Name = $"Drive {(char)('A' + drive)}",
        ShortName = $"{(char)('A' + drive)}",
        Description = "3½-inch floppy drive",
        FloppySize = FloppySize.Inch35,
        Controller = model switch
        {
            MsxModel.Nms8250 => "WD2793 in slot 3-3",
            MsxModel.Cx5m => "FD1793 in slot 2",
            _ => "FD1793 in slot 3"
        },
        Formats = ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "imd", "dmk", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 80,
        Sides = 2
    };

    private byte RomByte(ushort address) =>
        Answers(address) ? _rom[address & (RomSize - 1)] : (byte)0xFF;

    private byte Status(ushort address) => _nms
        ? NmsStatus(address & 3)
        : (address & 2) != 0
            ? (byte)0xFF
            : (byte)(0x3F | (Chip.InterruptRequest ? 0x80 : 0) | (Chip.DataRequest ? 0 : 0x40));

    // The bits that nothing drives are pulled high.
    private byte NmsStatus(int register) => register switch
    {
        0 => (byte)(0xFE | _side),
        1 => (byte)(0x7C | (Control & 0x83)),
        2 => 0xFF,
        _ => (byte)(0x3F | (Chip.DataRequest ? 0 : 0x80) | (Chip.InterruptRequest ? 0 : 0x40))
    };

    // The NMS 8250's two latches, the side's first.
    private void NmsLatch(int latch, byte value)
    {
        if (latch == 0) { _side = (byte)(value & 1); }
        else { Control = (byte)(value & 0x83); }
        bool motor = (Control & NmsMotorBit) != 0;
        int drive = (Control & 1) != 0 ? ((Control & 2) == 0 ? 1 : -1) : (motor ? 0 : -1);
        Chip.Control(drive, _side, motor, doubleDensity: true);
    }

    // With both drives selected their outputs would meet on one line; here the first is.
    private void Latch(byte value)
    {
        Control = value;
        int drive = (value & 1) != 0 ? 0 : (value & 2) != 0 ? 1 : -1;
        Chip.Control(drive, (value & SideBit) != 0 ? 1 : 0, (value & MotorBit) != 0, doubleDensity: true);
    }
}
