// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Via6522
{
    /// <summary>
    ///  Captures the VIA's state as it stands, without bringing its lazy timing to the clock's count, which a member
    ///  that reads it would do.
    /// </summary>
    /// <returns>The state.</returns>
    public State CaptureState() => new()
    {
        Orb = _orb,
        Ora = _ora,
        Ddrb = _ddrb,
        Ddra = _ddra,
        Acr = _acr,
        Pcr = _pcr,
        Ifr = _ifr,
        Ier = _ier,
        PortAInput = _portAInput,
        PortBInput = _portBInput,
        LatchedA = _latchedA,
        LatchedB = _latchedB,
        T1Latch = _t1Latch,
        T1Counter = _t1Counter,
        T2Latch = _t2Latch,
        T2Counter = _t2Counter,
        T1Reload = _t1Reload,
        T1Flagged = _t1Flagged,
        T2Reload = _t2Reload,
        T2CountsPulses = _t2CountsPulses,
        T1Armed = _t1Armed,
        T2Armed = _t2Armed,
        T1Delay = _t1Delay,
        T2Delay = _t2Delay,
        TimerB7 = _timerB7,
        Ca1 = _ca1,
        Ca2 = _ca2,
        Cb1 = _cb1,
        Cb2 = _cb2,
        Ca2Output = _ca2Output,
        Cb2Output = _cb2Output,
        Ca2Pulse = _ca2Pulse,
        Cb2Pulse = _cb2Pulse,
        Shift = _shift,
        ShiftBits = _shiftBits,
        ShiftClock = _shiftClock,
        ShiftActive = _shiftActive,
        SerialClock = _serialClock,
        OutputVersion = _outputVersion,
        Cycle = _cycle,
        NextEvent = _nextEvent,
        ClockCycles = _ownsClock ? _clock.Cycles : 0,
        ClockNextEvent = _ownsClock ? _clock.NextEvent : 0,
        OwnsClock = _ownsClock,
        Captured = true
    };

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>. A VIA on a machine's clock is restored after the machine
    ///  restores that clock, and wakes the clock for its next event. A consumer that keeps the VIA's
    ///  <see cref="OutputVersion"/> restores its own copy with it.
    /// </summary>
    /// <param name="state">The state.</param>
    /// <exception cref="ArgumentException">
    ///  The state is not one <see cref="CaptureState"/> made, or is from a VIA that keeps its clock differently.
    /// </exception>
    public void RestoreState(in State state)
    {
        if (!state.Captured || state.OwnsClock != _ownsClock)
        {
            throw new ArgumentException(
                "A state captured from a VIA that keeps its clock the same way is required.", nameof(state));
        }

        _orb = state.Orb;
        _ora = state.Ora;
        _ddrb = state.Ddrb;
        _ddra = state.Ddra;
        _acr = state.Acr;
        _pcr = state.Pcr;
        _ifr = state.Ifr;
        _ier = state.Ier;
        _portAInput = state.PortAInput;
        _portBInput = state.PortBInput;
        _latchedA = state.LatchedA;
        _latchedB = state.LatchedB;
        _t1Latch = state.T1Latch;
        _t1Counter = state.T1Counter;
        _t2Latch = state.T2Latch;
        _t2Counter = state.T2Counter;
        _t1Reload = state.T1Reload;
        _t1Flagged = state.T1Flagged;
        _t2Reload = state.T2Reload;
        _t2CountsPulses = state.T2CountsPulses;
        _t1Armed = state.T1Armed;
        _t2Armed = state.T2Armed;
        _t1Delay = state.T1Delay;
        _t2Delay = state.T2Delay;
        _timerB7 = state.TimerB7;
        _ca1 = state.Ca1;
        _ca2 = state.Ca2;
        _cb1 = state.Cb1;
        _cb2 = state.Cb2;
        _ca2Output = state.Ca2Output;
        _cb2Output = state.Cb2Output;
        _ca2Pulse = state.Ca2Pulse;
        _cb2Pulse = state.Cb2Pulse;
        _shift = state.Shift;
        _shiftBits = state.ShiftBits;
        _shiftClock = state.ShiftClock;
        _shiftActive = state.ShiftActive;
        _serialClock = state.SerialClock;
        _outputVersion = state.OutputVersion;
        _cycle = state.Cycle;
        _nextEvent = state.NextEvent;
        if (_ownsClock)
        {
            _clock.Restore(state.ClockCycles, state.ClockNextEvent);
        }
        else
        {
            _clock.Wake(_nextEvent);
        }
    }
}
