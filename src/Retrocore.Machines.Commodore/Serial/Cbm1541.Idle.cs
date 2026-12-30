// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Commodore.Serial;

public sealed partial class Cbm1541
{
    private const byte IdleOff = 0;
    private const byte IdleWatching = 1;
    private const byte IdleSleeping = 2;

    private readonly RepeatedLoop _loop = new(ramSize: 0x800);
    private byte _idleState = IdleWatching;
    private long _period;
    private long _slept;
    private long _remaining;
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
                ForgetIdle();
            }

            field = value;
            UpdateIdleState();
        }
    } = true;

    /// <summary>
    ///  Gets whether the drive is counting through an idle loop.
    /// </summary>
    internal bool IsAsleep => _idleState == IdleSleeping;

    private void UpdateIdleState()
    {
        if (!IdleSleepEnabled || Drive.Motor)
        {
            _idleState = IdleOff;
            ForgetIdle();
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
    ///  Invalidates the repeat on any VIA access other than an inert disk port B access.
    /// </summary>
    /// <param name="diskVia">Whether this is the disk VIA.</param>
    /// <param name="register">The register number.</param>
    /// <param name="write">Whether the access is a write.</param>
    /// <param name="value">The byte written, if any.</param>
    internal void WatchViaAccess(bool diskVia, byte register, bool write, byte value)
    {
        if (_loop.IsMarked && (!diskVia || register != 0 || !_via2.IsInertPortBAccess(write, value)))
        {
            ForgetIdle();
        }
    }

    private void ForgetIdle() => _loop.Forget();

    private void WatchIdle()
    {
        if (_blocked != 0
            || _irq
            || _viaInterrupt
            || _overflow
            || _releaseOverflow
            || !_gateArray.ByteReady
            || _gateArray.ByteReadyChanges != 0
            || (_lines & SerialLines.Atn) != 0
            || _processor.IsTakingInterrupt)
        {
            ForgetIdle();
            return;
        }

        if (!_processor.IsInstructionBoundary
            || _processor.Status != ProcessorExecutionStatus.Running
            || !_loop.Repeats(_viaClock, _processor.Registers, _ram))
        {
            return;
        }

        _period = _loop.Period;
        _remaining = _loop.Remaining;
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
            && _gateArray.WriteProtect == _writeProtected)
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
        _processor.SkipCycles((ulong)whole);
        _viaClock.Advance(whole);

        // Replay only the last partial turn, with the pins from before the wake. Its port writes cannot drive a
        // change on today's bus or operate the mechanism.
        _replaying = true;
        for (; tail != 0; tail--) { RunCycle(); }
        _replaying = false;
    }
}
