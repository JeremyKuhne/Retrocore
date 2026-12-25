// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The FS-A1WX's disk interface, in its slot 3-2: Toshiba's TC8566AF, which is a µPD765 with the registers around it, and
///  one 3½-inch drive.
/// </summary>
/// <remarks>
///  <para>
///   The schematic gives the chip the low address lines and a select from the machine's gate array. The registers'
///   addresses are the ones the ROM uses, at the end of page 1 and again of page 2, where the ROM's code runs that
///   it copies elsewhere:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$7FF8</c>, written: bits 0 and 1 select a drive, bit 2 is 0 to hold the controller in reset, and bits 4 to 7
///     run the drives' motors.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FF9</c>, written: bit 0 is the controller's terminal count, where bit 1 is 1, and bit 4 the chip's output
///     C4, where bit 5 is 1.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FFA</c>, read: the controller's main status.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$7FFB</c>: the controller's data.
///    </description>
///   </item>
///  </list>
///  <para>
///   The bits are read from what the ROM writes. The first register gets <c>$00</c> and then <c>$04</c> to start,
///   <c>$14</c> for drive 0 and <c>$25</c> for drive 1, the layout of the register on IBM's diskette adapter. The second
///   gets <c>$FA</c> to start, <c>$02</c> and <c>$03</c> for the terminal count, and <c>$20</c> and <c>$30</c> for C4, so
///   each odd bit is taken to let a write change the bit below it.
///  </para>
///  <para>
///   C4 turns on a transistor, Q6, that holds the controller's READY active; otherwise READY is the drive's own line.
///   The ROM turns C4 off to see whether a disk is turning, and on again for the command.
///  </para>
///  <para>
///   The program moves the bytes itself, so the controller's requests go nowhere.
///  </para>
/// </remarks>
public sealed class MsxTc8566DiskInterface : IMsxDiskInterface
{
    private const int Registers = 0x3FF8;

    private readonly byte[] _rom;
    private readonly Upd765FloppyDrives _drives;
    private bool _terminalCount;

    /// <summary>
    ///  Creates the interface with its ROM and an empty drive.
    /// </summary>
    /// <param name="rom">The ROM, 16K.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    public MsxTc8566DiskInterface(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != MsxDiskInterface.RomSize)
        {
            throw new ArgumentException($"A disk interface's ROM is 16K, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
        _drives = new(MsxTiming.ClockHertz, new Upd765DriveKind(LastCylinder: 81));
        DeviceInfo info = new()
        {
            Name = "Drive A",
            ShortName = "A",
            Description = "3½-inch floppy drive",
            FloppySize = FloppySize.Inch35,
            Controller = "TC8566AF in slot 3-2",
            Formats = ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
            SaveFormats = ["dsk", "imd", "dmk", "hfe"],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        };

        Drives = [new(_drives, 0, info) { DskFormat = StDiskFormat.Name }];

        Reset();
    }

    /// <summary>
    ///  Gets the controller and its drive.
    /// </summary>
    public Upd765FloppyDrives Chip => _drives;

    /// <inheritdoc/>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the last value of the register that selects the drive.
    /// </summary>
    public byte Control { get; private set; }

    /// <inheritdoc/>
    public bool Answers(ushort address) => (address & 0xC000) == 0x4000 || IsRegister(address);

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (!IsRegister(address)) { return RomByte(address); }
        return (address & 3) switch
        {
            2 => _drives.Controller.ReadStatus(),
            3 => _drives.Controller.ReadData(),
            _ => RomByte(address)
        };
    }

    /// <inheritdoc/>
    public byte Peek(ushort address)
    {
        if (!IsRegister(address)) { return RomByte(address); }
        return (address & 3) switch
        {
            2 => _drives.Controller.ReadStatus(),
            3 => _drives.Controller.PeekData(),
            _ => RomByte(address)
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (!IsRegister(address)) { return; }
        switch (address & 3)
        {
            case 0:
                Select(value);
                break;
            case 1:
                WriteLines(value);
                break;
            case 3:
                _drives.Controller.WriteData(value);
                break;
        }
    }

    /// <inheritdoc/>
    public void Tick() => _drives.Controller.Advance(1);

    /// <inheritdoc/>
    public void Reset()
    {
        _terminalCount = false;
        _drives.IsReadyWired = true;
        Select(0);
    }

    // $3FF8-$3FFB of pages 1 and 2.
    private static bool IsRegister(ushort address) =>
        (address & 0x3FFC) == Registers && address is >= 0x4000 and < 0xC000;

    private byte RomByte(ushort address) =>
        (address & 0xC000) == 0x4000 ? _rom[address & (MsxDiskInterface.RomSize - 1)] : (byte)0xFF;

    private void WriteLines(byte value)
    {
        if ((value & 0x20) != 0) { _drives.IsReadyWired = (value & 0x10) == 0; }
        if ((value & 0x02) == 0) { return; }
        bool count = (value & 0x01) != 0;
        if (count && !_terminalCount) { _drives.Controller.TerminalCount(); }
        _terminalCount = count;
    }

    private void Select(byte value)
    {
        Control = value;
        for (int drive = 0; drive < 4; drive++) { _drives.SetMotor(drive, (value & (0x10 << drive)) != 0); }
        _drives.Select(value & 3);
        _drives.Controller.ResetLine = (value & 0x04) == 0;
    }
}
