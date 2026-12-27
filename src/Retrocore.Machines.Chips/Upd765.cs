// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  An NEC µPD765 floppy disk controller, or Intel's 8272A, which is the same part: the one on IBM's 5¼-inch diskette
///  adapter.
/// </summary>
/// <remarks>
///  <para>
///   The program sends a command's bytes to the data register, the controller carries it out, and the program reads its
///   result bytes there; the main status register says which way the next byte goes and when. A sector's data goes by
///   DMA (<see cref="DataRequest"/>, <see cref="AcknowledgeRead"/> and <see cref="AcknowledgeWrite"/>) or, if the last
///   Specify command said so, through the data register with an interrupt for each byte. A transfer goes on from sector
///   to sector until the board gives <see cref="TerminalCount"/>.
///  </para>
///  <para>
///   The board clocks the chip at 8 MHz for 500 kilobits a second and at 4 MHz for 250, so <see cref="DataRate"/> sets
///   both the bytes' rate and the times that the data sheet gives for 8 MHz.
///  </para>
///  <para>
///   All this is from NEC's <i>µPD765 Single/Double Density Floppy Disk Controller</i> (December 1978) and Intel's
///   8272A data sheet in the <i>Microprocessor and Peripheral Handbook</i> (1989). These readings are where they leave
///   something open or differ, and the last two are where the controller doesn't do as they say:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     A byte is lost when the next is due and it still waits, a little later than the 13 µs of each 16 that the sheets
///     allow the program.
///    </description>
///   </item>
///   <item>
///    <description>
///     An ID field with a bad CRC ends a command only if it names the sector looked for.
///    </description>
///   </item>
///   <item>
///    <description>
///     The sheets' table of the sector a command's result names is for a command that Terminal Count ends. One that runs
///     past its last sector without Terminal Count names that last sector: the PCjr's BIOS, whose board has no Terminal
///     Count, counts the sectors it moved from it while the cylinder is still the one it asked for.
///    </description>
///   </item>
///   <item>
///    <description>
///     A sector that ends a command by its data mark leaves the result's sector number as it was, and one that is skipped
///     sets the control mark bit, both as in the table in Intel's data sheet for the later 82077.
///    </description>
///   </item>
///   <item>
///    <description>
///     After a reset the controller takes every drive as not ready before, so a drive that is ready interrupts once the
///     first scan of the four is over. A command that comes in the middle of a scan doesn't start it again: the
///     PCjr's BIOS sends Sense Interrupt Status over and over until it reads a drive's change. Any other command forgets
///     the changes not yet read, as IBM's PC BIOS, which reads one and goes on to a seek, needs.
///    </description>
///   </item>
///   <item>
///    <description>
///     The head load time is Intel's, 2 ms for each count; NEC's sheet has 2 ms more. A count of 0, which Intel leaves out,
///     is the shortest.
///    </description>
///   </item>
///   <item>
///    <description>
///     The sheets say a command that follows a seek's interrupt without a Sense Interrupt Status is taken as invalid. Here
///     it runs, and the seek's end stays to be read.
///    </description>
///   </item>
///   <item>
///    <description>
///     READY is looked at as a command starts, at each step of a seek and between commands, but not while data moves,
///     where the sheets end the command when it changes. IBM's boards tie it active.
///    </description>
///   </item>
///  </list>
/// </remarks>
public sealed partial class Upd765
{
    /// <summary>
    ///  The units.
    /// </summary>
    public const int UnitCount = 4;

    // Main status bits.
    private const byte RequestForMaster = 0x80;
    private const byte FromController = 0x40;
    private const byte NonDmaExecution = 0x20;
    private const byte ControllerBusy = 0x10;

    // Status register 0 bits.
    private const byte Abnormal = 0x40;
    private const byte Invalid = 0x80;
    private const byte ReadyChanged = 0xC0;
    private const byte SeekEnd = 0x20;
    private const byte EquipmentCheck = 0x10;
    private const byte NotReady = 0x08;

    // Status register 1 bits.
    private const byte EndOfCylinder = 0x80;
    private const byte DataError = 0x20;
    private const byte OverRun = 0x10;
    private const byte NoData = 0x04;
    private const byte NotWritable = 0x02;
    private const byte MissingAddressMark = 0x01;

    // Status register 2 bits.
    private const byte ControlMark = 0x40;
    private const byte DataErrorInData = 0x20;
    private const byte WrongCylinder = 0x10;
    private const byte ScanHit = 0x08;
    private const byte ScanNotSatisfied = 0x04;
    private const byte BadCylinder = 0x02;
    private const byte MissingDataMark = 0x01;

    // Times at 8 MHz, in microseconds: from a byte on the data register to the request for the next, and the scan of the
    // four units' READY lines.
    private const int RequestDelay = 12;
    private const int ScanTime = 220 + 220 + 220 + 440;

    private readonly IUpd765Board _board;
    private readonly int _clockHertz;
    private readonly byte[] _command = new byte[9];
    private readonly byte[] _results = new byte[7];
    private readonly bool[] _wasReady = new bool[UnitCount];
    private readonly byte[] _changes = new byte[UnitCount];
    private readonly Seek[] _seeks = [new(), new(), new(), new()];

    private int _dataRate = 250_000;
    private bool _resetLine;
    private Phase _phase;
    private Operation _operation;
    private int _commandLength;
    private int _commandCount;
    private int _resultLength;
    private int _resultCount;

    // When the next event is due: the soonest of the command's, a seek's and the scan's.
    private long _due;
    private long _phaseDue;
    private long _scanDue;
    private bool _isScanLate;
    private long _time;
    private long _clockOffset;
    private Func<long>? _clock;
    private Action<long>? _setDeadline;

    // When the main status register asks for the program again.
    private long _requestDue;

    // The results' interrupt, and a seek's end's or a drive's change's.
    private bool _resultInterrupt;
    private bool _attention;

    // The Specify command's step time and head times in milliseconds at 8 MHz.
    private int _stepTime = 16;
    private int _unloadTime = 240;
    private int _loadTime = 254;
    private bool _nonDma;

    /// <summary>
    ///  Creates the controller, out of reset.
    /// </summary>
    /// <param name="board">What its drive lines go to.</param>
    /// <param name="clockHertz">The rate of the ticks <see cref="Advance"/> takes.</param>
    public Upd765(IUpd765Board board, int clockHertz)
    {
        ArgumentNullException.ThrowIfNull(board);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(clockHertz);
        _board = board;
        _clockHertz = clockHertz;
        Reset();
    }

    /// <summary>
    ///  Gets the ticks since the controller was made.
    /// </summary>
    public long Time => _clock is { } clock ? clock() + _clockOffset : _time;

    /// <summary>
    ///  Takes time from a board clock instead of needing an <see cref="Advance"/> call every tick.
    /// </summary>
    /// <param name="clock">Gets the board's most recent clock.</param>
    /// <param name="setDeadline">Sets the event's clock, or <see cref="long.MaxValue"/> for none.</param>
    internal void FollowClock(Func<long> clock, Action<long> setDeadline)
    {
        _clockOffset = Time - clock();
        _clock = clock;
        _setDeadline = setDeadline;
        PublishDeadline(clock());
    }

    /// <summary>
    ///  Runs a scheduled event on the board's clock.
    /// </summary>
    /// <param name="tick">The board clock now being run.</param>
    internal void ClockEvent(long tick) => AdvanceFollowingClock(tick - 1, 1, tick);

    /// <summary>
    ///  Gets the time of the next controller event, or <see cref="long.MaxValue"/> if none is scheduled.
    /// </summary>
    internal long NextEvent => _due;

    /// <summary>
    ///  Gets or sets the board's data rate for MFM, in bits a second: 250,000 as on IBM's first adapter, or 300,000 or
    ///  500,000. FM has half of it.
    /// </summary>
    public int DataRate
    {
        get => _dataRate;
        set
        {
            ArgumentOutOfRangeException.ThrowIfNegativeOrZero(value);
            _dataRate = value;
        }
    }

    /// <summary>
    ///  Gets whether the controller asks for a byte to be moved by DMA (DRQ).
    /// </summary>
    public bool DataRequest => _request && !_nonDma;

    /// <summary>
    ///  Gets the interrupt output (INT).
    /// </summary>
    public bool Interrupt => _resultInterrupt || _attention || (_request && _nonDma);

    /// <summary>
    ///  Gets the unit the controller selects, 0-3.
    /// </summary>
    public int Unit { get; private set; }

    /// <summary>
    ///  Gets the head the controller selects, 0 or 1.
    /// </summary>
    public int Head { get; private set; }

    /// <summary>
    ///  Gets the sector number of the command under way.
    /// </summary>
    public byte Sector => _sectorNumber;

    /// <summary>
    ///  Gets whether a command moves data or a seek moves heads.
    /// </summary>
    public bool IsBusy => _phase is not (Phase.Command or Phase.Result) || AnySeeking;

    /// <summary>
    ///  Gets what the controller is doing with the drives.
    /// </summary>
    public DeviceActivity Activity
    {
        get
        {
            if (_phase is Phase.Command or Phase.Result)
            {
                return AnySeeking ? DeviceActivity.Seeking : DeviceActivity.Idle;
            }

            return IsWrite ? DeviceActivity.Writing : DeviceActivity.Reading;
        }
    }

    /// <summary>
    ///  Gets or sets the RESET input. While it is active the controller does nothing; it stops the command under way and
    ///  leaves the times that Specify set.
    /// </summary>
    public bool ResetLine
    {
        get => _resetLine;
        set
        {
            if (value == _resetLine) { return; }
            if (value) { StopWriting(); }
            Reset();
            _resetLine = value;
        }
    }

    private bool AnySeeking => _seeks[0].IsMoving || _seeks[1].IsMoving || _seeks[2].IsMoving || _seeks[3].IsMoving;

    /// <summary>
    ///  Reads the main status register.
    /// </summary>
    /// <returns>The register.</returns>
    public byte ReadStatus()
    {
        if (_resetLine) { return 0; }
        int status = 0;
        for (int unit = 0; unit < UnitCount; unit++)
        {
            if (_seeks[unit].IsMoving) { status |= 1 << unit; }
        }

        switch (_phase)
        {
            case Phase.Command:
                if (_commandCount > 0) { status |= ControllerBusy; }
                if (Time >= _requestDue) { status |= RequestForMaster; }
                break;
            case Phase.Result:
                status |= ControllerBusy | FromController;
                if (Time >= _requestDue) { status |= RequestForMaster; }
                break;
            default:
                status |= ControllerBusy;
                if (_nonDma)
                {
                    status |= NonDmaExecution;
                    if (_request) { status |= RequestForMaster; }
                }

                if (IsRead) { status |= FromController; }
                break;
        }

        return (byte)status;
    }

    /// <summary>
    ///  Reads the data register.
    /// </summary>
    /// <returns>
    ///  The next result byte, or the disk's byte when the program moves the data itself; otherwise the byte that was there
    ///  last.
    /// </returns>
    public byte ReadData()
    {
        if (_phase == Phase.Result)
        {
            _resultInterrupt = false;
            _data = _results[_resultCount++];
            _requestDue = Time + Microseconds(RequestDelay);
            if (_resultCount == _resultLength) { AwaitCommand(); }
            return _data;
        }

        if (_nonDma && IsRead) { _request = false; }
        return _data;
    }

    /// <summary>
    ///  Gets what <see cref="ReadData"/> would read, for the debugger.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte PeekData() => _phase == Phase.Result ? _results[_resultCount] : _data;

    /// <summary>
    ///  Writes the data register.
    /// </summary>
    /// <param name="value">A command's next byte, or the disk's when the program moves the data itself.</param>
    public void WriteData(byte value)
    {
        if (_resetLine) { return; }
        if (_phase == Phase.Command)
        {
            TakeCommand(value);
            return;
        }

        if (_nonDma && _request && !IsRead) { Supply(value); }
    }

    /// <summary>
    ///  Gives the byte that <see cref="DataRequest"/> asks to have moved to memory (DACK with RD).
    /// </summary>
    /// <returns>The byte.</returns>
    public byte AcknowledgeRead()
    {
        if (IsRead) { _request = false; }
        return _data;
    }

    /// <summary>
    ///  Takes the byte that <see cref="DataRequest"/> asks for from memory (DACK with WR).
    /// </summary>
    /// <param name="value">The byte.</param>
    public void AcknowledgeWrite(byte value)
    {
        if (_request && !IsRead) { Supply(value); }
    }

    /// <summary>
    ///  Pulses the terminal count input (TC): the command under way moves no more data. A read or write ends once it is
    ///  through with the sector, a scan with the byte and a format with the track; one still looking for its sector ends
    ///  at once.
    /// </summary>
    public void TerminalCount()
    {
        switch (_phase)
        {
            case Phase.Loading or Phase.AwaitingIndex or Phase.Searching:
                if (IsScan) { _status2 |= ScanNotSatisfied; }
                Finish();
                break;
            case Phase.Reading or Phase.Writing or Phase.Scanning or Phase.Ending or Phase.Formatting:
                // A byte the program has already given is still written.
                _terminated = true;
                _request = false;
                break;
        }
    }

    /// <summary>
    ///  Lets time pass.
    /// </summary>
    /// <param name="ticks">The ticks.</param>
    public void Advance(long ticks)
    {
        if (_clock is { } clock)
        {
            long now = clock();
            AdvanceFollowingClock(now, ticks, now);
            return;
        }

        long end = _time + ticks;
        if (_due > end) { _time = end; }
        else { AdvanceTo(end); }
    }

    private void AdvanceFollowingClock(long start, long ticks, long now)
    {
        // While running an event, the controller sees that event's own time, not the board's clock.
        Func<long>? clock = _clock;
        _clock = null;
        _time = start + _clockOffset;
        AdvanceTo(_time + ticks);
        _clockOffset += start + ticks - now;
        _clock = clock;
        PublishDeadline(now);
    }

    private void AdvanceTo(long end)
    {
        while (_due <= end)
        {
            _time = Math.Max(_time, _due);
            RunDue();
        }

        _time = end;
    }

    private void RunDue()
    {
        if (Time >= _phaseDue)
        {
            _phaseDue = long.MaxValue;
            RunPhase();
        }

        for (int unit = 0; unit < UnitCount; unit++)
        {
            if (Time >= _seeks[unit].Due) { StepUnit(unit); }
        }

        if (Time >= _scanDue) { Scan(); }
        Schedule();
    }

    private void Schedule()
    {
        long due = Math.Min(_phaseDue, _scanDue);
        foreach (Seek seek in _seeks) { due = Math.Min(due, seek.Due); }
        _due = due;
        if (_clock is { } clock) { PublishDeadline(clock()); }
    }

    private void PublishDeadline(long now) =>
        _setDeadline?.Invoke(_due == long.MaxValue ? long.MaxValue : Math.Max(now + 1, _due - _clockOffset));

    private void Reset()
    {
        _phase = Phase.Command;
        _commandCount = 0;
        _request = _resultInterrupt = _attention = false;
        _phaseDue = long.MaxValue;
        _requestDue = Time;
        _isLoaded = false;
        Unit = Head = 0;
        foreach (Seek seek in _seeks) { seek.Clear(); }
        Array.Clear(_wasReady);
        Array.Clear(_changes);
        _scanDue = Time + Microseconds(ScanTime);
        _isScanLate = false;
        Schedule();
    }

    // Looks at the units' READY lines, which it does only between commands: a scan that a command keeps from its end
    // ends right after the command.
    private void Scan()
    {
        _isScanLate = !_resetLine && (_phase != Phase.Command || _commandCount > 0);
        _scanDue = _resetLine || _isScanLate ? long.MaxValue : Time + Microseconds(ScanTime);
        if (_resetLine || _isScanLate) { return; }
        for (int unit = 0; unit < UnitCount; unit++)
        {
            bool ready = _board.IsReady(unit);
            if (ready == _wasReady[unit]) { continue; }
            _wasReady[unit] = ready;
            _changes[unit] = (byte)(ReadyChanged | (ready ? 0 : NotReady) | unit);
            _attention = true;
        }
    }

    private void AwaitCommand()
    {
        _phase = Phase.Command;
        _commandCount = 0;

        // Another drive's seek may have ended behind the one just read.
        _attention |= _operation == Operation.SenseInterrupt && _seeks.Any(seek => seek.IsEnded);
        if (_isScanLate)
        {
            _isScanLate = false;
            _scanDue = Time;
            Schedule();
        }
    }

    private long Microseconds(long time) => time * _clockHertz / 2 / _dataRate;

    private long Milliseconds(long time) => time * _clockHertz * 500 / _dataRate;

    // The ticks that a number of the disk's bytes take.
    private long ByteTicks(long count) => count * (IsMfm ? 8 : 16) * _clockHertz / _dataRate;
}
