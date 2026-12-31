// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mk68901
{
    private readonly Timer _timerA = new(TimerAChannel, TimerALine);
    private readonly Timer _timerB = new(TimerBChannel, TimerBLine);
    private readonly Timer _timerC = new(TimerCChannel, 0);
    private readonly Timer _timerD = new(TimerDChannel, 0);
    private readonly Timer[] _timers;
    private long _nextTimeout = long.MaxValue;
    private long _deferredClocks;

    /// <summary>
    ///  Gets or sets the level on TAI, timer A's input.
    /// </summary>
    public bool TimerAInput
    {
        get => _timerA.Input;
        set => SetTimerInput(_timerA, value);
    }

    /// <summary>
    ///  Gets or sets the level on TBI, timer B's input.
    /// </summary>
    public bool TimerBInput
    {
        get => _timerB.Input;
        set => SetTimerInput(_timerB, value);
    }

    /// <summary>
    ///  Gets the level on TAO, which each time-out of timer A inverts.
    /// </summary>
    public bool TimerAOutput => _timerA.Output;

    /// <summary>
    ///  Gets the level on TBO, which each time-out of timer B inverts.
    /// </summary>
    public bool TimerBOutput => _timerB.Output;

    /// <summary>
    ///  Gets the level on TCO, which each time-out of timer C inverts.
    /// </summary>
    public bool TimerCOutput => _timerC.Output;

    /// <summary>
    ///  Gets the level on TDO, which each time-out of timer D inverts.
    /// </summary>
    public bool TimerDOutput
    {
        get
        {
            SettleTimers();
            return _timerD.Output;
        }
    }

    /// <summary>
    ///  Gets whether the level on timer B's input counts or gates the timer.
    /// </summary>
    internal bool CountsDisplay => _timerB.Control >= Timer.EventCount;

    /// <summary>
    ///  Gets whether the next transition of TBI can change the count, pulse gate or interrupt.
    /// </summary>
    internal bool TimerBEdgeMatters => _timerB.IsPulseWidth
        || (_timerB.Control == Timer.EventCount && !_timerB.Active);

    private void ResetTimers()
    {
        SettleTimers();
        foreach (Timer timer in _timers)
        {
            timer.SetControl(0);
            timer.Output = false;
        }

        GateTimers();
        FindNextTimeout();
    }

    private void SetTimerInput(Timer timer, bool level)
    {
        if (timer.Input == level) { return; }
        SettleTimers();
        timer.Input = level;
        GateTimers();
        FindNextTimeout();
        DetectEdges();
    }

    private void WriteTimerControl(Timer timer, byte value)
    {
        // Bit 4 forces the output low during the write.
        if ((value & 0x10) != 0) { timer.Output = false; }
        timer.SetControl(value & 0x0F);
        FindNextTimeout();

        // Entering or leaving the pulse width mode can itself make an edge.
        DetectEdges();
    }

    private byte ReadTimer(Timer timer)
    {
        SettleTimers();
        return (byte)timer.Counter;
    }

    private void FindNextTimeout()
    {
        // A baud clock without a character or interrupt to signal can count with the next observation.
        long baud = (_enabled & (1 << TimerDChannel)) != 0 || _sending != Sending.Nothing || CanStart
            ? _timerD.ClocksToTimeout : long.MaxValue;

        _nextTimeout = Math.Min(
            Math.Min(_timerA.ClocksToTimeout, _timerB.ClocksToTimeout),
            Math.Min(_timerC.ClocksToTimeout, baud));
    }

    // Deferred time ends before any time-out that can signal an interrupt or clock the active transmitter.
    private void SettleTimers()
    {
        long clocks = _deferredClocks;
        if (clocks == 0) { return; }

        _deferredClocks = 0;
        foreach (Timer timer in _timers) { timer.Advance(clocks); }
        if (_nextTimeout != long.MaxValue) { _nextTimeout -= clocks; }
    }

    // Takes the timers' inputs through their edge bits: the level lets a timer in pulse width mode run, and in event
    // count mode the active edge, or a change of the edge bit that looks like one, is a count.
    private void GateTimers()
    {
        Gate(_timerA);
        Gate(_timerB);

        void Gate(Timer timer)
        {
            bool active = timer.InputIsActive(_activeEdge);
            bool counts = active && !timer.Active;
            timer.Active = active;
            if (counts && timer.Control == Timer.EventCount && timer.Count())
            {
                _delayed &= ~(1 << timer.Channel);
                Latch(timer.Channel);
            }
        }
    }
}
