// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Sol;

/// <summary>
///  Processor Technology Helios II S-100 disk controller and formatter: ports <c>$F0</c>–<c>$F7</c>, PerSci 270
///  dual-drive carriage sharing, 1-second head-load one-shot (<c>U15</c>), 40 ms head-load settle timer, ~350 µs
///  header-to-data crossover gap, ~12-byte <c>HOLD</c> DMA bursts, hardware CRC-16 checks, and primitive track
///  erase (<em>Helios II Disk Memory System Manual</em>, 730009, 2nd printing, Mar 1978, §7.3–§7.12, Tables 7-2..7-5,
///  Figs. 7-1..7-13).
/// </summary>
public sealed class HeliosController : IS100Card
{
    /// <summary>
    ///  Base I/O port address (<c>$F0</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte BasePort = 0xF0;

    /// <summary>
    ///  Number of consecutive I/O ports decoded (<c>$F0</c>–<c>$F7</c>, §7.10.1 B p. 7-15).
    /// </summary>
    public const int PortCount = 8;

    /// <summary>
    ///  Status input port (<c>$F0</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte StatusPort = 0xF0;

    /// <summary>
    ///  Transfer command output port (<c>$F1</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte TransferCommandPort = 0xF1;

    /// <summary>
    ///  Spare port (<c>$F2</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte SparePort = 0xF2;

    /// <summary>
    ///  Transfer length low-byte output port (<c>$F3</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte LengthLowPort = 0xF3;

    /// <summary>
    ///  Transfer length high-nibble output port (<c>$F4</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte LengthHighPort = 0xF4;

    /// <summary>
    ///  DMA starting address low-byte output port; clears <c>U33</c> status latches (<c>$F5</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte AddressLowPort = 0xF5;

    /// <summary>
    ///  DMA starting address high-byte output port (<c>$F6</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte AddressHighPort = 0xF6;

    /// <summary>
    ///  PerSci 270 drive command output port (<c>$F7</c>, Table 7-2 p. 7-4).
    /// </summary>
    public const byte DriveCommandPort = 0xF7;

    /// <summary>
    ///  Maximum number of PerSci 270 logical units addressed by port <c>$F7</c> (Table 7-5 p. 7-5).
    /// </summary>
    public const int MaximumUnits = 8;

    /// <summary>
    ///  Status port (<c>$F0</c>) bit masks (Table 7-3 p. 7-4).
    /// </summary>
    private const byte StatusTc = 0x01;
    private const byte StatusSReady = 0x02;
    private const byte StatusAbort = 0x04;
    private const byte StatusCrcError = 0x08;
    private const byte StatusCrcChecked = 0x10;
    private const byte StatusDiskReadyNot = 0x20;
    private const byte StatusSeekCompleteNot = 0x40;
    private const byte StatusIndexNot = 0x80;

    /// <summary>
    ///  Transfer command port (<c>$F1</c>) active-low bit masks (Table 7-4 p. 7-4, §7.10.1 G pp. 7-18..20).
    /// </summary>
    private const byte TransferEraseNot = 0x01;
    private const byte TransferWriteNot = 0x02;
    private const byte TransferHeaderNotData = 0x04;
    private const byte TransferExecuteNot = 0x08;

    /// <summary>
    ///  Drive command port (<c>$F7</c>) active-low bit masks (Table 7-5 p. 7-5).
    /// </summary>
    private const byte DriveStepNot = 0x01;
    private const byte DriveInwardNot = 0x02;
    private const byte DriveSelect1Not = 0x04;
    private const byte DriveSelect2Not = 0x08;
    private const byte DriveRestoreNot = 0x10;
    private const byte DriveLoadHead0Not = 0x20;
    private const byte DriveLoadHead1Not = 0x40;
    private const byte DriveSelectDisk1Not = 0x80;

    // 360 RPM (6 rev/s) at 2.045455 MHz -> 21,306 states/sector × 16 = 340,896 states/rev (~10.4 ms/sector).
    private const int StatesPerSector = SolTiming.ClockHertz / (6 * HeliosDisk.SectorsPerTrack);
    private const int StatesPerRevolution = StatesPerSector * HeliosDisk.SectorsPerTrack;

    // 250 kbit/s (31,250 bytes/s, 32 us/byte) -> ~65 CPU states per disk byte.
    private const int StatesPerByte = SolTiming.ClockHertz / 31250;

    // Index hole immediately precedes sector mark 0 (§7.4.1 p. 7-6): ~2 ms window.
    private const int IndexWindowStates = SolTiming.ClockHertz * 2 / 1000;
    private const int IndexStartState = StatesPerRevolution - IndexWindowStates;

    // Head-load management timers (U15, §7.10.1 I–K pp. 7-20..21).
    private const ulong HeadLoadHoldStates = SolTiming.ClockHertz;
    private const ulong HeadLoadSettleStates = SolTiming.ClockHertz * 40 / 1000;

    // DMA burst size and byte pace (~12 bytes at 1.5 us/byte, §7.7.4 p. 7-11, §7.10.2 B p. 7-25).
    private const int DmaBurstBytes = 12;
    private const int StatesPerDmaByte = 3;

    // Block intra-sector offsets in bytes (Fig. 7-1 p. 7-7, §7.4.2 p. 7-8).
    private const int HeaderFieldStartByte = 16;
    private const int HeaderFieldEndByte = HeaderFieldStartByte + HeliosDisk.HeaderBytes;
    private const int HeaderCrcEndByte = HeaderFieldEndByte + 3;
    private const int DataCrossoverByte = HeaderCrcEndByte + HeliosDisk.DataPreamblePreCrossoverZeros;
    private const int DataFieldStartByte = DataCrossoverByte + HeliosDisk.DataPreamblePostCrossoverZeros + 1;

    private const int HeaderFieldStartState = HeaderFieldStartByte * StatesPerByte;
    private const int HeaderFieldEndState = HeaderFieldEndByte * StatesPerByte;
    private const int HeaderCrcEndState = HeaderCrcEndByte * StatesPerByte;
    private const int DataCrossoverState = DataCrossoverByte * StatesPerByte;
    private const int DataFieldStartState = DataFieldStartByte * StatesPerByte;

    private readonly HeliosDrive[] _drives;
    private readonly HeliosCarriage[] _carriages;
    private readonly IDevice[] _devices;
    private readonly Queue<byte> _fifo = new(16);

    // Controller clock and diskette rotational position (0..StatesPerRevolution - 1).
    private ulong _clock;
    private int _trackPosition;
    private int _currentSector;

    // Latched transfer command and configuration registers.
    private int _transferLength;
    private ushort _dmaAddress;
    private byte _driveCommand = 0xFF;
    private int _selectedUnit;

    // U33 latched status flags (cleared by OUT $F5, §7.10.1 H p. 7-20, §7.10.2 J.6 p. 7-36).
    private bool _tc;
    private bool _abort;
    private bool _crcError;
    private bool _crcChecked;

    // Head-load management state (U15, §7.10.1 I–K pp. 7-20..21).
    private bool _headLoadTimerRunning;
    private ulong _headLoadExpiresAt;
    private bool _headLoaded;
    private bool _headSettlePending;
    private ulong _headSettleUntil;

    // Pending transfer command (port $F1 with ERASE*=1, EXECUTE*=0).
    private bool _transferPending;
    private bool _pendingWrite;
    private bool _pendingHeader;

    // Active erase state (port $F1 with ERASE*=0).
    private bool _erasing;
    private bool _eraseFormatted;

    // Active DMA transfer state machine.
    private bool _dmaActive;
    private bool _waitingDataCrossover;
    private bool _isHeaderTransfer;
    private bool _isWriteTransfer;
    private bool _transferDone;
    private bool _headerTcSignaled;
    private bool _headerCrcSignaled;
    private int _activeTrack;
    private int _activeSector;
    private int _activeElapsedStates;
    private int _requestedLength;
    private int _bytesProduced;
    private int _bytesRemaining;
    private int _dmaWaitStates;
    private int _nextWriteBurstState;
    private bool _holdActive;
    private bool _crcPendingAfterDma;
    private int _crcFireState;
    private bool _crcValidPending;
    private bool _overReadPending;
    private bool _missingDataField;
    private byte[] _writeBuffer = [];

    /// <summary>
    ///  Creates a Helios II controller with <paramref name="unitCount"/> PerSci 270 units (paired on shared carriages:
    ///  units 0 &amp; 1 share carriage 0, units 2 &amp; 3 share carriage 1, etc.).
    /// </summary>
    /// <param name="unitCount">Number of logical units (<c>2</c> for Model 2, <c>4</c> for Model 4; 1–8).</param>
    public HeliosController(int unitCount = 2)
    {
        if (unitCount is < 1 or > MaximumUnits)
        {
            throw new ArgumentOutOfRangeException(
                nameof(unitCount),
                unitCount,
                $"Helios II supports 1 to {MaximumUnits} units.");
        }

        int carriageCount = (unitCount + 1) / 2;
        _carriages = new HeliosCarriage[carriageCount];
        for (int index = 0; index < carriageCount; index++)
        {
            _carriages[index] = new();
        }

        _drives = new HeliosDrive[unitCount];
        for (int unit = 0; unit < unitCount; unit++)
        {
            _drives[unit] = new(this, _carriages[unit >> 1], unit);
        }

        _devices = [.. _drives];
    }

    /// <summary>
    ///  Gets the PerSci 270 logical units attached to this controller.
    /// </summary>
    public IReadOnlyList<HeliosDrive> Drives => _drives;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => _devices;

    /// <inheritdoc/>
    public bool Holds => false;

    /// <inheritdoc/>
    public bool RequestsHold => _holdActive;

    /// <summary>
    ///  Gets the currently selected drive unit, or <see langword="null"/> if the selected unit is not fitted.
    /// </summary>
    public HeliosDrive? SelectedDrive => (uint)_selectedUnit < (uint)_drives.Length ? _drives[_selectedUnit] : null;

    /// <summary>
    ///  Gets whether the selected unit's read/write head is currently loaded onto the diskette.
    /// </summary>
    public bool IsHeadLoaded => _headLoaded;

    /// <summary>
    ///  Gets whether the controller is currently writing data or erasing a track.
    /// </summary>
    public bool IsWriting => _erasing || (_dmaActive && _isWriteTransfer);

    /// <summary>
    ///  Gets whether the controller is actively transferring or waiting for a pending command.
    /// </summary>
    public bool IsBusy => _dmaActive || _transferPending || _erasing || _holdActive;

    /// <summary>
    ///  Gets the logical sector (<c>0</c>–<c>15</c>) currently under the heads.
    /// </summary>
    public int CurrentSector => _currentSector;

    /// <summary>
    ///  Gets the current 16-bit DMA memory address counter.
    /// </summary>
    public ushort DmaAddress => _dmaAddress;

    /// <summary>
    ///  Gets the current 12-bit transfer length register.
    /// </summary>
    public int TransferLength => _transferLength;

    /// <summary>
    ///  Gets the last drive command byte written to port <c>$F7</c>.
    /// </summary>
    public byte DriveCommand => _driveCommand;

    /// <summary>
    ///  Gets whether the controller is currently in the index hole window (<c>INDEX*</c> active-low).
    /// </summary>
    public bool IsIndex => _trackPosition >= IndexStartState;

    /// <inheritdoc/>
    public MemoryKind Answers(ushort address) => MemoryKind.None;

    /// <inheritdoc/>
    public byte Read(ushort address) => 0xFF;

    /// <inheritdoc/>
    public byte Peek(ushort address) => 0xFF;

    /// <inheritdoc/>
    public bool AnswersPort(byte port) => (port & 0xF8) == BasePort;

    /// <inheritdoc/>
    public byte ReadPort(byte port)
    {
        if (port != StatusPort)
        {
            return 0xFF;
        }

        // Reading $F0 triggers/renews the 1-second head-load one-shot U15 (§7.10.1 I, pp. 7-20..21).
        _headLoadTimerRunning = true;
        _headLoadExpiresAt = _clock + HeadLoadHoldStates;
        UpdateHeadLoadState();
        return BuildStatus();
    }

    /// <inheritdoc/>
    public byte PeekPort(byte port) => port == StatusPort ? BuildStatus() : (byte)0xFF;

    /// <inheritdoc/>
    public void WritePort(byte port, byte value)
    {
        switch (port)
        {
            case TransferCommandPort:
                WriteTransferCommand(value);
                break;
            case LengthLowPort:
                _transferLength = (_transferLength & 0x0F00) | value;
                break;
            case LengthHighPort:
                _transferLength = (_transferLength & 0x00FF) | ((value & 0x0F) << 8);
                break;
            case AddressLowPort:
                _dmaAddress = (ushort)((_dmaAddress & 0xFF00) | value);
                // OUT $F5 clears U33 latched status (TC, ABORT, CRC_ERR, CRC_CHK; §7.10.1 H p. 7-20).
                ClearStatusLatches();
                break;
            case AddressHighPort:
                _dmaAddress = (ushort)((_dmaAddress & 0x00FF) | (value << 8));
                break;
            case DriveCommandPort:
                WriteDriveCommand(value);
                break;
        }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        _transferPending = false;
        _pendingWrite = false;
        _pendingHeader = false;
        _erasing = false;
        _eraseFormatted = false;
        _dmaActive = false;
        _waitingDataCrossover = false;
        _holdActive = false;
        _fifo.Clear();
        _headLoadTimerRunning = false;
        _headLoaded = false;
        _headSettlePending = false;
        _crcPendingAfterDma = false;
        _overReadPending = false;
        _missingDataField = false;
        _headerTcSignaled = false;
        _headerCrcSignaled = false;
        _transferDone = false;
        _driveCommand = 0xFF;
        _selectedUnit = 0;
        _dmaWaitStates = 0;
        ClearStatusLatches();
    }

    /// <inheritdoc/>
    public void Tick(ushort address, bool reading)
    {
        _clock++;

        int previousSector = _currentSector;
        int nextPosition = _trackPosition + 1;
        bool wrapped = nextPosition >= StatesPerRevolution;
        if (wrapped)
        {
            nextPosition = 0;
        }

        _trackPosition = nextPosition;
        _currentSector = nextPosition / StatesPerSector;
        bool sectorMark = wrapped || _currentSector != previousSector;

        if (_headLoadTimerRunning && _clock >= _headLoadExpiresAt)
        {
            _headLoadTimerRunning = false;
            _headLoaded = false;
            _headSettlePending = false;
        }

        if (_erasing && wrapped && !_eraseFormatted)
        {
            ExecuteEraseIfPossible();
        }

        if (!_dmaActive && !_waitingDataCrossover && !_transferPending && !_headSettlePending)
        {
            return;
        }

        HeliosDrive? drive = SelectedDrive;
        HeliosDisk? disk = drive?.Disk;
        if (sectorMark && _headSettlePending && _clock >= _headSettleUntil)
        {
            _headSettlePending = false;
        }

        if (_waitingDataCrossover)
        {
            _activeElapsedStates++;
            if (!_transferPending || _pendingHeader || disk is null)
            {
                _waitingDataCrossover = false;
            }
            else if (_activeElapsedStates >= DataCrossoverState)
            {
                _waitingDataCrossover = false;
                StartDataTransfer(_activeTrack, _activeSector, _pendingWrite, disk);
            }
        }

        if (_dmaActive)
        {
            AdvanceActiveTransfer(disk);
        }

        if (sectorMark
            && !_dmaActive
            && !_waitingDataCrossover
            && _transferPending
            && !_headSettlePending
            && _headLoaded
            && drive is not null
            && disk is not null)
        {
            OnSectorMark(drive, disk);
        }
    }

    /// <inheritdoc/>
    public void StepDma(bool busReleased, IS100Bus bus)
    {
        if (!_holdActive || !busReleased)
        {
            return;
        }

        if (_dmaWaitStates > 0)
        {
            _dmaWaitStates--;
            return;
        }

        if (_isWriteTransfer)
        {
            StepWriteDma(bus);
        }
        else
        {
            StepReadDma(bus);
        }
    }

    /// <summary>
    ///  Cancels any active head-load or transfer state referencing a diskette being ejected from
    ///  <paramref name="drive"/>.
    /// </summary>
    /// <param name="drive">The drive whose diskette is being removed.</param>
    internal void NotifyDiskRemoved(HeliosDrive drive)
    {
        if (SelectedDrive != drive)
        {
            return;
        }

        _headLoaded = false;
        _headSettlePending = false;
        _erasing = false;
        if (_dmaActive || _transferPending || _waitingDataCrossover)
        {
            _transferPending = false;
            _abort = true;
            EndTransfer();
        }
    }

    private byte BuildStatus()
    {
        HeliosDrive? drive = SelectedDrive;
        bool diskReady = drive?.Disk is not null;
        bool seekComplete = drive is not null && drive.Carriage.IsSeekComplete(_clock);
        bool sready = !_headSettlePending && !_transferPending && !_dmaActive && !_erasing;

        int status = 0;
        if (_tc) { status |= StatusTc; }
        if (sready) { status |= StatusSReady; }
        if (_abort) { status |= StatusAbort; }
        if (_crcError) { status |= StatusCrcError; }
        if (_crcChecked) { status |= StatusCrcChecked; }
        if (!diskReady) { status |= StatusDiskReadyNot; }
        if (!seekComplete) { status |= StatusSeekCompleteNot; }
        if (!IsIndex) { status |= StatusIndexNot; }
        return (byte)status;
    }

    private void ClearStatusLatches()
    {
        _tc = false;
        _abort = false;
        _crcError = false;
        _crcChecked = false;
    }

    private void WriteTransferCommand(byte value)
    {
        if ((value & TransferEraseNot) == 0)
        {
            // ERASE* active-low: forces WRITE and TC high and formats the track continuously (§7.10.2 K p. 7-36).
            _transferPending = false;
            EndTransfer();
            if (!_erasing)
            {
                _erasing = true;
                _eraseFormatted = false;
            }

            _tc = true;
            return;
        }

        if (_erasing)
        {
            if (!_eraseFormatted)
            {
                ExecuteEraseIfPossible();
            }

            _erasing = false;
            _eraseFormatted = false;
        }

        if ((value & TransferExecuteNot) != 0)
        {
            // EXECUTE* high cancels any pending transfer (§7.11.4 p. 7-52).
            _transferPending = false;
            return;
        }

        _pendingWrite = (value & TransferWriteNot) == 0;
        _pendingHeader = (value & TransferHeaderNotData) != 0;
        _transferPending = true;
    }

    private void WriteDriveCommand(byte value)
    {
        int previousUnit = _selectedUnit;
        bool wasHeadLoaded = _headLoaded;
        _driveCommand = value;

        _selectedUnit = ((value & DriveSelect2Not) == 0 ? 4 : 0)
            + ((value & DriveSelect1Not) == 0 ? 2 : 0)
            + ((value & DriveSelectDisk1Not) == 0 ? 1 : 0);

        bool unitChanged = _selectedUnit != previousUnit;
        if (unitChanged && (_dmaActive || _transferPending || _waitingDataCrossover || _erasing))
        {
            _transferPending = false;
            _erasing = false;
            _eraseFormatted = false;
            _abort = true;
            EndTransfer();
        }

        HeliosDrive? drive = SelectedDrive;
        if (drive is not null)
        {
            if ((value & DriveRestoreNot) == 0)
            {
                drive.Carriage.Restore(_clock);
            }
            else if ((value & DriveStepNot) == 0)
            {
                bool inward = (value & DriveInwardNot) == 0;
                drive.Carriage.Step(inward, _clock);
            }
        }

        UpdateHeadLoadState(!unitChanged && wasHeadLoaded);
    }

    private void UpdateHeadLoadState(bool? previousOverride = null)
    {
        bool wasLoaded = previousOverride ?? _headLoaded;
        bool commandLoadsHead = (_selectedUnit & 1) == 0
            ? (_driveCommand & DriveLoadHead0Not) == 0
            : (_driveCommand & DriveLoadHead1Not) == 0;

        bool nowLoaded = _headLoadTimerRunning && commandLoadsHead && SelectedDrive is not null;
        _headLoaded = nowLoaded;
        if (nowLoaded && !wasLoaded)
        {
            _headSettlePending = true;
            _headSettleUntil = _clock + HeadLoadSettleStates;
        }
        else if (!nowLoaded)
        {
            _headSettlePending = false;
        }
    }

    private void ExecuteEraseIfPossible()
    {
        if (SelectedDrive is not { Disk: { IsWriteProtected: false } disk } drive || !_headLoaded)
        {
            return;
        }

        disk.EraseTrack(drive.Track);
        _eraseFormatted = true;
    }

    private void OnSectorMark(HeliosDrive drive, HeliosDisk disk)
    {
        if (!_pendingHeader)
        {
            HeliosSectorSlot dataSlot = disk.Slot(drive.Track, _currentSector);
            if (!dataSlot.HasHeader)
            {
                return;
            }

            // Per §7.10.2 I & I.5 (pp. 7-34..35), MISSED sets ABORT at RSECT but does NOT cancel the pending data
            // transfer; it runs at this block's data crossover unless software cancels with OUT $F1, $FF.
            _abort = true;
            _waitingDataCrossover = true;
            _activeTrack = drive.Track;
            _activeSector = _currentSector;
            _activeElapsedStates = 0;
            return;
        }

        HeliosSectorSlot slot = disk.Slot(drive.Track, _currentSector);
        if (!_pendingWrite && !slot.HasHeader)
        {
            // Interior sector of a multi-sector block has no header sync; RSECT is suppressed (§7.11.3 A.2 p. 7-48).
            return;
        }

        StartHeaderTransfer(drive.Track, _currentSector, _pendingWrite);
    }

    private void StartHeaderTransfer(int track, int sector, bool isWrite)
    {
        _transferPending = false;
        _dmaActive = true;
        _isHeaderTransfer = true;
        _isWriteTransfer = isWrite;
        _transferDone = false;
        _headerTcSignaled = false;
        _headerCrcSignaled = false;
        _activeTrack = track;
        _activeSector = sector;
        _activeElapsedStates = 0;
        _requestedLength = _transferLength;
        _bytesProduced = 0;
        _bytesRemaining = _transferLength;
        _fifo.Clear();
        _holdActive = false;
        _dmaWaitStates = 0;
        _crcPendingAfterDma = false;
        _overReadPending = false;
        _missingDataField = false;

        if (isWrite)
        {
            _writeBuffer = _requestedLength > 0 ? new byte[_requestedLength] : [];
            if (_requestedLength == 0)
            {
                _tc = true;
                _transferDone = true;
            }
            else
            {
                _nextWriteBurstState = 0;
                _holdActive = true;
            }
        }
        else if (_requestedLength == 0)
        {
            _tc = true;
            _headerTcSignaled = true;
            _transferDone = true;
        }
    }

    private void StartDataTransfer(int track, int sector, bool isWrite, HeliosDisk disk)
    {
        _transferPending = false;
        _dmaActive = true;
        _isHeaderTransfer = false;
        _isWriteTransfer = isWrite;
        _transferDone = false;
        _activeTrack = track;
        _activeSector = sector;
        _activeElapsedStates = DataCrossoverState;
        _requestedLength = _transferLength;
        _bytesProduced = 0;
        _bytesRemaining = _transferLength;
        _fifo.Clear();
        _holdActive = false;
        _dmaWaitStates = 0;
        _crcPendingAfterDma = false;
        _overReadPending = false;
        _missingDataField = false;

        HeliosSectorSlot slot = disk.Slot(track, sector);
        if (isWrite)
        {
            _writeBuffer = _requestedLength > 0 ? new byte[_requestedLength] : [];
            if (_requestedLength == 0)
            {
                _tc = true;
                _transferDone = true;
            }
            else
            {
                _nextWriteBurstState = DataCrossoverState;
                _holdActive = true;
            }

            return;
        }

        if (!slot.HasData)
        {
            _missingDataField = true;
            return;
        }

        if (_requestedLength == 0)
        {
            _tc = true;
            _transferDone = true;
            _crcPendingAfterDma = true;
            _crcValidPending = slot.IsDataCrcValid;
            _crcFireState = DataFieldStartState + ((slot.Data.Length + 3) * StatesPerByte);
        }
    }

    private void AdvanceActiveTransfer(HeliosDisk? disk)
    {
        if (disk is null)
        {
            _abort = true;
            EndTransfer();
            return;
        }

        _activeElapsedStates++;
        HeliosSectorSlot slot = disk.Slot(_activeTrack, _activeSector);

        if (_isHeaderTransfer)
        {
            AdvanceHeaderTransfer(slot, disk);
        }
        else
        {
            AdvanceDataTransfer(slot, disk);
        }
    }

    private void AdvanceHeaderTransfer(HeliosSectorSlot slot, HeliosDisk disk)
    {
        if (_isWriteTransfer)
        {
            if (_bytesRemaining > 0 && !_holdActive && _activeElapsedStates >= _nextWriteBurstState)
            {
                _holdActive = true;
            }

            if (_bytesRemaining == 0 && !_transferDone)
            {
                CommitHeaderWrite(disk);
            }
        }
        else
        {
            int available = Math.Min(_requestedLength, HeliosDisk.HeaderBytes);
            while (_bytesProduced < available
                && _activeElapsedStates >= HeaderFieldStartState + ((_bytesProduced + 1) * StatesPerByte))
            {
                _fifo.Enqueue(slot.Header[_bytesProduced]);
                _bytesProduced++;
                if (_fifo.Count >= DmaBurstBytes || _bytesProduced == available)
                {
                    _holdActive = true;
                }
            }

            if (!_headerTcSignaled && _bytesProduced == available && _bytesRemaining == 0 && !_holdActive)
            {
                _tc = true;
                _headerTcSignaled = true;
                _transferDone = true;
            }

            if (!_headerCrcSignaled && _activeElapsedStates >= HeaderCrcEndState && _requestedLength >= HeliosDisk.HeaderBytes)
            {
                _crcChecked = true;
                _crcError = !slot.IsHeaderCrcValid;
                if (_requestedLength > HeliosDisk.HeaderBytes)
                {
                    _abort = true;
                    _tc = true;
                }

                _headerCrcSignaled = true;
            }
        }

        // At Data Crossover, chain immediately into a pending data command on this exact sector (§7.10.1 G p. 7-19).
        if (_activeElapsedStates >= DataCrossoverState && !_holdActive)
        {
            if (_transferPending && !_pendingHeader)
            {
                StartDataTransfer(_activeTrack, _activeSector, _pendingWrite, disk);
            }
            else
            {
                EndTransfer();
            }
        }
    }

    private void AdvanceDataTransfer(HeliosSectorSlot slot, HeliosDisk disk)
    {
        if (_missingDataField)
        {
            if (_activeElapsedStates >= DataFieldStartState)
            {
                _abort = true;
                EndTransfer();
            }

            return;
        }

        if (_isWriteTransfer)
        {
            if (_bytesRemaining > 0 && !_holdActive && _activeElapsedStates >= _nextWriteBurstState)
            {
                _holdActive = true;
            }

            if (_bytesRemaining == 0 && !_transferDone && _activeElapsedStates >= DataFieldStartState)
            {
                CommitDataWrite(disk);
            }

            int finishState = DataFieldStartState + ((_requestedLength + 3) * StatesPerByte);
            if (_transferDone && !_holdActive && _activeElapsedStates >= finishState)
            {
                EndTransfer();
            }

            return;
        }

        int dataLength = slot.Data.Length;
        int available = Math.Min(_requestedLength, dataLength);
        while (_bytesProduced < available
            && _activeElapsedStates >= DataFieldStartState + ((_bytesProduced + 1) * StatesPerByte))
        {
            _fifo.Enqueue(slot.Data[_bytesProduced]);
            _bytesProduced++;
            if (_fifo.Count >= DmaBurstBytes || _bytesProduced == available)
            {
                _holdActive = true;
            }
        }

        if (_bytesProduced == available && _bytesRemaining == 0 && !_holdActive && !_transferDone)
        {
            // Stop HOLD DMA and latch TC immediately at requested count (byte _requestedLength is never written).
            // Per §7.10.2 H.3.d & J (pp. 7-33..36), keep reading to the block's trailing RMC so CRC_CHK fires for
            // PTDOS's padded-block reads while BOOTLOAD exits on TC=1 before RMC arrives (CRC_CHK=0, CRC_ERR=0).
            _tc = true;
            _transferDone = true;
            _crcPendingAfterDma = true;
            _crcValidPending = slot.IsDataCrcValid;
            _crcFireState = DataFieldStartState + ((dataLength + 3) * StatesPerByte);
        }
        else if (_requestedLength > dataLength
            && _bytesProduced == dataLength
            && _fifo.Count == 0
            && !_holdActive
            && !_overReadPending)
        {
            _overReadPending = true;
            _crcPendingAfterDma = true;
            _crcValidPending = slot.IsDataCrcValid;
            _crcFireState = DataFieldStartState + ((dataLength + 3) * StatesPerByte);
        }

        if (_crcPendingAfterDma && _activeElapsedStates >= _crcFireState)
        {
            _crcChecked = true;
            _crcError = !_crcValidPending;
            if (_overReadPending)
            {
                _abort = true;
                _tc = true;
            }

            EndTransfer();
        }
    }

    private void StepReadDma(IS100Bus bus)
    {
        if (_fifo.Count == 0 || _bytesRemaining == 0)
        {
            _holdActive = false;
            return;
        }

        byte value = _fifo.Dequeue();
        bus.Deposit(_dmaAddress++, value);
        _bytesRemaining--;
        _dmaWaitStates = StatesPerDmaByte - 1;

        if (_fifo.Count == 0 || _bytesRemaining == 0)
        {
            _holdActive = false;
        }
    }

    private void StepWriteDma(IS100Bus bus)
    {
        if (_bytesRemaining == 0)
        {
            _holdActive = false;
            return;
        }

        int offset = _requestedLength - _bytesRemaining;
        _writeBuffer[offset] = bus.ReadDma(_dmaAddress++);
        _bytesRemaining--;
        _dmaWaitStates = StatesPerDmaByte - 1;

        bool burstDone = (_requestedLength - _bytesRemaining) % DmaBurstBytes == 0;
        if (_bytesRemaining == 0 || burstDone)
        {
            _holdActive = false;
            _nextWriteBurstState = _activeElapsedStates + (DmaBurstBytes * StatesPerByte);
        }
    }

    private void CommitHeaderWrite(HeliosDisk disk)
    {
        _tc = true;
        _transferDone = true;
        if (disk.IsWriteProtected)
        {
            return;
        }

        Span<byte> header = stackalloc byte[HeliosDisk.HeaderBytes];
        header.Clear();
        int copyLength = Math.Min(_writeBuffer.Length, HeliosDisk.HeaderBytes);
        _writeBuffer.AsSpan(0, copyLength).CopyTo(header);
        disk.WriteHeader(_activeTrack, _activeSector, header);
    }

    private void CommitDataWrite(HeliosDisk disk)
    {
        _tc = true;
        _transferDone = true;
        if (disk.IsWriteProtected)
        {
            return;
        }

        int span = HeliosDisk.SectorSpan(_writeBuffer.Length);
        if (_activeSector + span > HeliosDisk.SectorsPerTrack)
        {
            // Sector mark 0 falls inside the block (OVER INDEX, §7.10.2 I.4 p. 7-35).
            _abort = true;
        }

        disk.WriteData(_activeTrack, _activeSector, _writeBuffer);
    }

    private void EndTransfer()
    {
        _dmaActive = false;
        _waitingDataCrossover = false;
        _holdActive = false;
        _fifo.Clear();
        _crcPendingAfterDma = false;
        _overReadPending = false;
        _missingDataField = false;
        _transferDone = false;
        _headerTcSignaled = false;
        _headerCrcSignaled = false;
    }
}
