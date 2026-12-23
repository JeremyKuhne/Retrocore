// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  SMC's HDC 9234 universal disk controller: up to four drives, each a floppy or an ST506 hard disk drive, behind two
///  addresses, data and command, with DMA to a memory of its own.
/// </summary>
/// <remarks>
///  <para>
///   From SMC's data sheet: the registers and their pointer, the status bits, the step rates, the ID field, verify and
///   data transfer sequences that the read and write commands share, and the format's ID table. The chip runs on a 10
///   MHz clock, which <see cref="Advance"/> counts.
///  </para>
///  <para>
///   The disks turn and a command waits for its sector, but a sector's bytes move by DMA all at once as its data field
///   ends: the memory is the controller's own, so nothing sees them arrive one by one, and no overrun can happen. Error
///   correction has nothing to correct in an image, so a data error is always a CRC error, tried again as often as the
///   retry count says.
///  </para>
///  <para>
///   The model's reading where the data sheet is silent: only a restore looks at the drive's READY, so a read without a
///   disk ends when no ID field has passed in the time the chip allows; a write to a protected disk that the
///   termination register doesn't stop writes nothing; the user outputs change with a drive select, as a format has its
///   sector size where they were; and the ready change status, Write Long and the tape backup commands are not modeled,
///   the last ending at once with a data transfer error. Nor is a seek, read or write in the IBM PC/AT's hard disk
///   format, in which the head byte has the sector's size where the others have the cylinder's high bits: a drive
///   selected with it is sought and read as one with the other format.
///  </para>
///  <para>
///   The data sheet disagrees with itself on bit 4 of the commands that write: 1 is the normal data mark in its format
///   command's text, and the deleted one in its write commands' and its table of the commands. It is the normal one
///   here for them all, since Myarc's disk controller sets it both to format a floppy disk and to write its sectors.
///  </para>
/// </remarks>
public sealed partial class Hdc9234
{
    /// <summary>
    ///  The rate of the clock <see cref="Advance"/> counts.
    /// </summary>
    public const int ClockHz = 10_000_000;

    // The registers, by pointer; reading and writing the same one may reach different things.
    private const int DesiredSectorRegister = 3;
    private const int HeadRegister = 4;
    private const int CylinderRegister = 5;
    private const int CountRegister = 6;
    private const int RetryRegister = 7;
    private const int ModeRegister = 8;
    private const int TerminationRegister = 9;
    private const int DataRegister = 10;

    // Interrupt status bits. Bits 4-3 are the termination code.
    private const byte InterruptPending = 0x80;
    private const byte DmaRequest = 0x40;
    private const byte Done = 0x20;
    private const byte BadSector = 0x01;

    // Chip status bits. Bits 1-0 are the drive.
    private const byte RetryAttempted = 0x80;
    private const byte CrcError = 0x20;
    private const byte DeletedData = 0x10;
    private const byte SyncError = 0x08;
    private const byte CompareError = 0x04;

    // Termination register bits.
    private const byte InterruptOnDone = 0x20;
    private const byte StopOnDeletedData = 0x10;
    private const byte StopOnWriteProtect = 0x04;

    private readonly IHdc9234Board _board;
    private readonly byte[] _registers = new byte[DataRegister + 1];
    private int _pointer;
    private byte _interruptStatus;
    private byte _chipStatus;

    // The ID field last read.
    private byte _currentHead;
    private byte _currentCylinder;
    private byte _currentIdent;

    // The drive select outputs, -1 for none, and the type of drive the select command named.
    private int _select = -1;
    private DriveType _type;

    // Where the format's ID table is: a drive select moves the DMA registers out of the way of its parameters.
    private int _idTable;
    private bool _inReset;

    /// <summary>
    ///  Creates the controller, reset.
    /// </summary>
    /// <param name="board">The board's drives and memory.</param>
    public Hdc9234(IHdc9234Board board)
    {
        _board = board;
        Clear();
    }

    /// <summary>
    ///  Gets the INT output, which a read of the interrupt status clears.
    /// </summary>
    public bool Interrupt => (_interruptStatus & InterruptPending) != 0;

    /// <summary>
    ///  Gets the DIP output: whether a sector's data is moving by DMA.
    /// </summary>
    public bool DmaInProgress => _phase is Phase.Transferring && (_command & 1) != 0 || _phase is Phase.Writing;

    /// <summary>
    ///  Gets whether a command is running.
    /// </summary>
    public bool IsBusy => _phase != Phase.Idle;

    /// <summary>
    ///  Gets the drive select output that is active, 0-3, or -1 for none.
    /// </summary>
    public int SelectedDrive => _select;

    /// <summary>
    ///  Gets the user outputs: the retry count register's low four bits, as the last drive select found them.
    /// </summary>
    public int UserOutputs { get; private set; }

    /// <summary>
    ///  Gets the head the head outputs select.
    /// </summary>
    public int Head => _registers[HeadRegister] & 0x0F;

    /// <summary>
    ///  Gets the desired sector register.
    /// </summary>
    public byte Sector => _registers[DesiredSectorRegister];

    /// <summary>
    ///  Gets the last command written.
    /// </summary>
    public byte LastCommand => _command;

    /// <summary>
    ///  Gets what the running command does with the selected drive.
    /// </summary>
    public DeviceActivity Activity => _phase switch
    {
        Phase.Idle or Phase.Finishing => DeviceActivity.Idle,
        Phase.Restoring or Phase.Stepping or Phase.Settling or Phase.Polling => DeviceActivity.Seeking,
        _ => _command >= 0x60 ? DeviceActivity.Writing : DeviceActivity.Reading
    };

    /// <summary>
    ///  Gets or sets the reset input, which holds the chip reset while it is active.
    /// </summary>
    public bool IsInReset
    {
        get => _inReset;
        set
        {
            _inReset = value;
            if (value)
            {
                Clear();
            }
        }
    }

    /// <summary>
    ///  Reads the register the pointer is at, and moves the pointer on, up to the data register.
    /// </summary>
    /// <returns>The value.</returns>
    public byte ReadData()
    {
        byte value = PeekData();
        MovePointer();
        return value;
    }

    /// <summary>
    ///  Gets what <see cref="ReadData"/> would read, without moving the pointer.
    /// </summary>
    /// <returns>The value.</returns>
    public byte PeekData() => _pointer switch
    {
        HeadRegister => _currentHead,
        CylinderRegister => _currentCylinder,
        CountRegister => _currentIdent,
        ModeRegister => (byte)(_chipStatus | (_select & 3)),
        TerminationRegister => DriveStatus,
        _ => _registers[_pointer]
    };

    /// <summary>
    ///  Writes the register the pointer is at, and moves the pointer on, up to the data register.
    /// </summary>
    /// <param name="value">The value.</param>
    public void WriteData(byte value)
    {
        if (_inReset)
        {
            return;
        }

        _registers[_pointer] = value;
        MovePointer();
    }

    /// <summary>
    ///  Reads the interrupt status, which clears the interrupt.
    /// </summary>
    /// <returns>The status.</returns>
    public byte ReadStatus()
    {
        byte value = PeekStatus();
        _interruptStatus &= unchecked((byte)~InterruptPending);
        return value;
    }

    /// <summary>
    ///  Gets what <see cref="ReadStatus"/> would read, without clearing the interrupt.
    /// </summary>
    /// <returns>The status.</returns>
    public byte PeekStatus() => (byte)(_interruptStatus | (DmaInProgress ? DmaRequest : 0));

    // The selected drive, if any.
    private IHdc9234Drive? Selected => _select < 0 ? null : _board.Drive(_select, UserOutputs);

    private bool IsHardDisk => _type is DriveType.HardDiskAt or DriveType.HardDisk;

    // Mode bit 4 picks FM, for floppies and hard disks alike.
    private bool IsSingleDensity => (_registers[ModeRegister] & 0x10) != 0;

    private byte DriveStatus
    {
        get
        {
            if (Selected is not { } drive)
            {
                return 0;
            }

            int value = (drive.IsSeekComplete ? 0x20 : 0)
                | (drive.IsTrackZero ? 0x10 : 0)
                | (drive.IsWriteProtected ? 0x04 : 0)
                | (drive.IsReady ? 0x02 : 0);

            // The index passes the head for 100 µs of each revolution.
            return (byte)(value | (_time % RotationTicks(drive) < 1000 ? 0x40 : 0));
        }
    }

    // The DMA registers, low byte first.
    private int DmaAddress
    {
        get => _registers[0] | (_registers[1] << 8) | (_registers[2] << 16);
        set
        {
            _registers[0] = (byte)value;
            _registers[1] = (byte)(value >> 8);
            _registers[2] = (byte)(value >> 16);
        }
    }

    private void MovePointer()
    {
        if (_pointer < DataRegister)
        {
            _pointer++;
        }
    }

    private void Clear()
    {
        Array.Clear(_registers);
        _pointer = DataRegister;
        _interruptStatus = 0;
        _chipStatus = 0;
        _currentHead = _currentCylinder = _currentIdent = 0;
        _select = -1;
        UserOutputs = 0;
        _type = DriveType.HardDiskAt;
        _idTable = 0;
        _phase = Phase.Idle;
        _wait = 0;
        _error = 0;
        _code = Success;
    }
}
