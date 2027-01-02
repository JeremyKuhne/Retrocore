// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Commodore.Serial;

/// <content>Sleeping through the DOS's idle loop, as <see cref="Cbm1541"/> does.</content>
public sealed partial class Cbm1571
{
    private const byte IdleOff = 0;
    private const byte IdleWatching = 1;
    private const byte IdleSleeping = 2;

    private readonly RepeatedLoop _loop = new(ramSize: 0x800);
    private byte _idleState = IdleWatching;

    // The loop's turn, and the microseconds slept and left to sleep.
    private long _period;
    private long _slept;
    private long _remaining;

    // The bus's lines and the write protect sensor as the processor last saw them, which it sees again in a replay.
    private SerialLines _lines;
    private bool _writeProtected;
    private bool _replaying;

    /// <summary>
    ///  Gets or sets whether the drive may sleep.
    /// </summary>
    internal bool IdleSleepEnabled
    {
        get => field;
        set
        {
            if (!value)
            {
                CatchUp();
                _loop.Forget();
            }

            field = value;
            UpdateIdleState();
        }
    } = true;

    /// <summary>
    ///  Gets whether the drive is counting through an idle loop.
    /// </summary>
    internal bool IsAsleep => _idleState == IdleSleeping;

    private int CyclesPerMicrosecond => FastMode ? 2 : 1;

    private bool SensesWriteProtect => _gateArray.WriteProtect || Drive.Floppy is { IsWriteProtected: true };

    private void UpdateIdleState()
    {
        if (!IdleSleepEnabled || Drive.Motor)
        {
            _idleState = IdleOff;
            _loop.Forget();
        }
        else if (_idleState == IdleOff)
        {
            _idleState = IdleWatching;
        }
    }

    // Callers can keep a chip or a view of RAM and access it later without going through the drive.
    private T Expose<T>(T part)
    {
        IdleSleepEnabled = false;
        return part;
    }

    /// <summary>
    ///  Invalidates the repeat on any chip access other than an inert access of VIA 2's port B.
    /// </summary>
    /// <param name="isPortB">Whether the access is of VIA 2's port B.</param>
    /// <param name="write">Whether the access is a write.</param>
    /// <param name="value">The byte written, if any.</param>
    internal void WatchChipAccess(bool isPortB, bool write, byte value)
    {
        if (_loop.IsMarked && (!isPortB || !_via2.IsInertPortBAccess(write, value))) { _loop.Forget(); }
    }

    private void WatchIdle()
    {
        if (_blocked != 0
            || _irq
            || _chipInterrupt
            || _overflow
            || _releaseOverflow
            || _byteHeld
            || !_gateArray.ByteReady
            || _gateArray.ByteReadyChanges != 0
            || (_lines & SerialLines.Atn) != 0
            || _processor.IsTakingInterrupt)
        {
            _loop.Forget();
            return;
        }

        if (!_processor.IsInstructionBoundary
            || _processor.Status != ProcessorExecutionStatus.Running
            || !_loop.Repeats(_clock, _processor.Registers, _ram))
        {
            return;
        }

        // The loop is looked for as a microsecond starts, so its turn is whole microseconds.
        _period = _loop.Period / CyclesPerMicrosecond;
        _remaining = _loop.Remaining / CyclesPerMicrosecond;
        _idleState = IdleSleeping;
    }

    private bool TryIdleCycle()
    {
        if (_idleState == IdleWatching) { WatchIdle(); }
        return _idleState == IdleSleeping && SleepCycle();
    }

    private bool SleepCycle()
    {
        if (_remaining != 0
            && _mount == Drive.MountGeneration
            && _bus.SampledBy(Port) == _lines
            && SensesWriteProtect == _writeProtected)
        {
            _remaining--;
            _slept++;
            return true;
        }

        CatchUp();
        return false;
    }

    private void CatchUp()
    {
        if (!IsAsleep) { return; }
        long tail = _slept % _period;
        long whole = _slept - tail;
        _idleState = IdleWatching;
        _slept = 0;
        _processor.SkipCycles((ulong)(whole * CyclesPerMicrosecond));
        _clock.Advance(whole * CyclesPerMicrosecond);
        _controller.Advance(whole);

        // Replay only the last partial turn, with the pins from before the wake. Its port writes cannot drive a
        // change on today's bus or operate the mechanism.
        _replaying = true;
        for (; tail != 0; tail--) { RunMicrosecond(); }
        _replaying = false;
    }
}
