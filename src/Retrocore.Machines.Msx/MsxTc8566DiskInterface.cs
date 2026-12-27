// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The FS-A1WX's or FS-A1ST's disk interface, in its slot 3-2: Toshiba's TC8566AF, which is a µPD765 with the
///  registers around it, and one 3½-inch drive.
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
///  <para>
///   The FS-A1ST's has the same registers from <c>$7FF2</c> to <c>$7FF5</c>, by its ROM's code, and two more. The
///   last two bits written at <c>$7FF0</c> choose which 16K of its 64K ROM shows, which that ROM's code does at the
///   same place in all four; and in <c>$7FF1</c>, bit 4 is the drive's change line, 0 while the disk may be another.
///   That <c>$7FF0</c> reads the bank back, that bits 0 and 1 of <c>$7FF1</c> are 1 and the rest 0, and that reads of
///   page 2 get them too, is from MAME's <c>disk.cpp</c> (BSD-3-Clause, Wilbert Pol). The
///   machine's ROM writes the lines and the data there, and the other registers are taken to be alike.
///  </para>
/// </remarks>
public sealed class MsxTc8566DiskInterface : IMsxDiskInterface
{
    /// <summary>
    ///  The size of the FS-A1ST's ROM: three banks of MSX-DOS2's and one of MSX-DOS1's.
    /// </summary>
    public const int StRomSize = 0x1_0000;

    // The chip's four registers, on either machine, and the two before them on the FS-A1ST.
    private const int WxRegisters = 0x3FF8;
    private const int StRegisters = 0x3FF2;
    private const int BankRegister = 0x3FF0;
    private const int ChangeRegister = 0x3FF1;

    private readonly byte[] _rom;
    private readonly Upd765FloppyDrives _drives;
    private readonly bool _isSt;
    private bool _terminalCount;
    private int _bank;
    private MsxBus? _board;
    private bool _directClock;

    /// <summary>
    ///  Creates the interface with its ROM and an empty drive.
    /// </summary>
    /// <param name="rom">The ROM, 16K for the FS-A1WX's or 64K for the FS-A1ST's.</param>
    /// <exception cref="ArgumentException">The ROM is neither.</exception>
    public MsxTc8566DiskInterface(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is not (MsxDiskInterface.RomSize or StRomSize))
        {
            throw new ArgumentException($"A disk interface's ROM is 16K or 64K, not {rom.Length} bytes.", nameof(rom));
        }

        _isSt = rom.Length == StRomSize;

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
    /// <remarks>
    ///  A caller may retain this handle and access the chip directly. Its clock then runs even between port accesses.
    /// </remarks>
    public Upd765FloppyDrives Chip
    {
        get
        {
            SettleAccess();
            _directClock = true;
            Schedule();
            return _drives;
        }
    }

    /// <summary>
    ///  Uses the board's clock to run the controller on demand.
    /// </summary>
    /// <param name="board">The board with the controller.</param>
    internal void AttachClock(MsxBus board)
    {
        _board = board;
        SettledClock = board.BoardClock;
        Schedule();
    }

    /// <summary>
    ///  Advances the controller to a scheduled board clock.
    /// </summary>
    /// <param name="clock">The board clock up to which to run.</param>
    internal void Settle(long clock)
    {
        long owed = clock - SettledClock;
        if (owed == 0) { return; }
        _drives.Controller.Advance(owed);
        SettledClock = clock;
        Schedule();
    }

    private void SettleAccess()
    {
        if (_board is { } board) { Settle(board.BoardClock); }
    }

    private void Schedule()
    {
        if (_board is not { } board) { return; }
        Upd765 controller = _drives.Controller;
        long due = controller.NextEvent;
        long next = due == long.MaxValue ? due : SettledClock + Math.Max(1, due - controller.Time);
        board.SetDiskDeadline(_directClock ? SettledClock + 1 : next);
    }

    /// <inheritdoc/>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the most recent board clock run by the controller.
    /// </summary>
    internal long SettledClock { get; private set; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the last value of the register that selects the drive.
    /// </summary>
    public byte Control { get; private set; }

    /// <inheritdoc/>
    public bool Answers(ushort address) => (address & 0xC000) == 0x4000 || Register(address) >= 0;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        switch (Register(address))
        {
            case 2:
                SettleAccess();
                return _drives.Controller.ReadStatus();
            case 3:
                SettleAccess();
                byte data = _drives.Controller.ReadData();
                Schedule();
                return data;
            case Bank:
                return (byte)_bank;
            case Change:
                return DiskChange();
            default:
                return RomByte(address);
        }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address)
    {
        int register = Register(address);
        if (register is 2 or 3) { SettleAccess(); }
        return register switch
        {
            2 => _drives.Controller.ReadStatus(),
            3 => _drives.Controller.PeekData(),
            Bank => (byte)_bank,
            Change => DiskChange(),
            _ => RomByte(address)
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (Register(address))
        {
            case 0:
                SettleAccess();
                Select(value);
                Schedule();
                break;
            case 1:
                SettleAccess();
                WriteLines(value);
                Schedule();
                break;
            case 3:
                SettleAccess();
                _drives.Controller.WriteData(value);
                Schedule();
                break;
            case Bank:
                _bank = value & 3;
                break;
        }
    }

    /// <inheritdoc/>
    public void Tick()
    {
        SettleAccess();
        _drives.Controller.Advance(1);
        Schedule();
    }

    /// <inheritdoc/>
    public void Reset()
    {
        SettleAccess();
        _terminalCount = false;
        _bank = 0;
        _drives.IsReadyWired = true;
        Select(0);
        Schedule();
    }

    // The registers, in pages 1 and 2: from 0, the drive's, the lines', the status and the data; and the FS-A1ST's
    // other two.
    private const int Bank = 4;
    private const int Change = 5;

    private int Register(ushort address)
    {
        int offset = address & 0x3FFF;
        if (address is < 0x4000 or >= 0xC000 || offset < BankRegister) { return -1; }
        if (_isSt && offset == BankRegister) { return Bank; }
        if (_isSt && offset == ChangeRegister) { return Change; }
        int register = offset - (_isSt ? StRegisters : WxRegisters);
        return register is >= 0 and < 4 ? register : -1;
    }

    /// <summary>
    ///  Reads only the disk ROM, without decoding the registers at the end of the page.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The ROM byte or open bus outside its page.</returns>
    internal byte RomByte(ushort address) => (address & 0xC000) == 0x4000
        ? _rom[(_bank * MsxDiskInterface.RomSize) | (address & (MsxDiskInterface.RomSize - 1))]
        : (byte)0xFF;

    // The drives' change lines, 0 for a disk that may be another, in bit 4; bit 5 is for a second drive, which isn't there.
    private byte DiskChange() => (byte)(0x03 | (_drives.IsDiskChanged(0) ? 0 : 0x10));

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
