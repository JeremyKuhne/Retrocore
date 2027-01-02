// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A Mockingboard with two 6522 VIAs and two AY-3-8910 PSGs.
/// </summary>
/// <remarks>
///  The caller routes the slot's page, such as C400-C4FF, using the address's low byte and calls Tick once per
///  CPU cycle. Bit 7 selects the right VIA (at 80 in the page); bits 4-6 are not decoded. VIA PA carries AY data;
///  PB2 is active-low RESET, PB1 BDIR and PB0 BC1. Controls 4, 7, 6 and 5 respectively
///  mean inactive, address latch, register write and register read.
///  Digital bus levels settle on each access; writes/latches act on entry to their control
///  state, not repeatedly on CPU ticks. PSGs clock at the CPU rate. Left PSG channels mix
///  to the left output, right PSG channels to the right output.
/// </remarks>
[Stateful]
public sealed partial class Mockingboard : IApple2SlotCard
{
    // The VIAs keep time against the card's clock, which Tick advances, and the card keeps their interrupt from one
    // look to the next, looking again only once the clock says one of them may have changed it.
    private readonly CycleClock _clock = new();
    private readonly Via6522 _leftVia;
    private readonly Via6522 _rightVia;
    private bool _interruptRequested;
    private readonly Ay38910 _leftAy = new();
    private readonly Ay38910 _rightAy = new();
    private int _leftControl = -1;
    private int _rightControl = -1;

    // The clock's count the AYs have run to, and whether that is the clock's now. They run only when their output is
    // read or a bus changes, the cycles between at once, each counting only while its RESET is high; but while
    // something reads their output every cycle, as a mixer that is heard does, Tick runs them a clock at a time, so
    // the reads find them at the clock.
    private long _ayCycle;
    private bool _aysAtClock;
    private bool _outputRead;

    /// <summary>
    ///  Creates a reset card.
    /// </summary>
    public Mockingboard()
    {
        _leftVia = new(_clock);
        _rightVia = new(_clock);
        Reset();
    }

    /// <summary>
    ///  Gets the logical OR of both enabled VIA interrupt levels.
    /// </summary>
    public bool InterruptRequested
    {
        get
        {
            if (_clock.Due)
            {
                _clock.Rest();
                // Both looked at, so each catches up to its next event.
                _interruptRequested = _leftVia.InterruptRequested | _rightVia.InterruptRequested;
                _clock.Wake(_leftVia.NextEventCycle);
                _clock.Wake(_rightVia.NextEventCycle);
            }

            return _interruptRequested;
        }
    }

    /// <summary>
    ///  Gets the current normalized left PSG output.
    /// </summary>
    public float Left
    {
        get
        {
            _outputRead = true;
            if (!_aysAtClock) { CatchUp(); }
            return _leftAy.Output;
        }
    }

    /// <summary>
    ///  Gets the current normalized right PSG output.
    /// </summary>
    public float Right
    {
        get
        {
            _outputRead = true;
            if (!_aysAtClock) { CatchUp(); }
            return _rightAy.Output;
        }
    }

    /// <summary>
    ///  Reads the addressed VIA and acknowledges its register-access side effects.
    /// </summary>
    /// <param name="offset">The low byte of the address in the slot's page.</param>
    /// <returns>The selected VIA register data.</returns>
    public byte Read(byte offset)
    {
        bool right = (offset & 128) != 0;
        Synchronize(right);
        return (right ? _rightVia : _leftVia).Read(offset);
    }

    /// <summary>
    ///  Reads the addressed VIA without changing any card state.
    /// </summary>
    /// <param name="offset">The low byte of the address in the slot's page.</param>
    /// <returns>The selected VIA register data.</returns>
    public byte Peek(byte offset) => ((offset & 128) != 0 ? _rightVia : _leftVia).Peek(offset);

    /// <summary>
    ///  Writes the addressed VIA and settles the connected AY bus.
    /// </summary>
    /// <param name="offset">The low byte of the address in the slot's page.</param>
    /// <param name="value">The register data.</param>
    public void Write(byte offset, byte value)
    {
        bool right = (offset & 128) != 0;
        (right ? _rightVia : _leftVia).Write(offset, value);
        Synchronize(right);
    }

    /// <summary>
    ///  Advances both VIAs and PSGs by one CPU clock. Reset-held PSGs do not advance.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The chips run lazily against the card's clock, which this advances: the VIAs as they are accessed or an
    ///   event of theirs comes, the PSGs as their output is read or their bus changes, or with the clock while their
    ///   output was read in the cycle before.
    ///  </para>
    /// </remarks>
    public void Tick()
    {
        _clock.Advance();
        if (!_outputRead)
        {
            _aysAtClock = false;
            return;
        }

        // A read since the last Tick left the AYs at the clock; run them through this one.
        _outputRead = false;
        _ayCycle++;
        if ((_leftControl & 4) != 0) { _leftAy.Tick(); }
        if ((_rightControl & 4) != 0) { _rightAy.Tick(); }
    }

    /// <summary>
    ///  Resets the VIAs, whose timers and shift registers keep their values, and the PSGs, and restores pulled-up,
    ///  unconnected input pins.
    /// </summary>
    public void Reset()
    {
        _leftVia.PortAInput = _leftVia.PortBInput = 255;
        _rightVia.PortAInput = _rightVia.PortBInput = 255;
        _leftVia.Reset();
        _rightVia.Reset();
        _ayCycle = _clock.Cycles;
        _aysAtClock = true;
        _leftAy.Reset();
        _rightAy.Reset();
        _leftControl = _rightControl = -1;
        Synchronize(right: false);
        Synchronize(right: true);
    }

    // Runs the PSGs to the clock, each for the clocks its RESET, which its control lines last set, let it count. The
    // control lines are port B's low bits, which only a VIA write or reset changes, and Read, Write and Reset
    // synchronize the PSGs then; the VIA's timer drives only PB7.
    private void CatchUp()
    {
        long now = _clock.Cycles;
        long cycles = now - _ayCycle;
        _ayCycle = now;
        _aysAtClock = true;
        if (cycles == 0)
        {
            return;
        }

        if ((_leftControl & 4) != 0) { _leftAy.Advance(cycles); }
        if ((_rightControl & 4) != 0) { _rightAy.Advance(cycles); }
    }

    private void Synchronize(bool right)
    {
        // The PSGs run to now under the control lines as they were.
        CatchUp();
        Via6522 via = right ? _rightVia : _leftVia;
        Ay38910 ay = right ? _rightAy : _leftAy;
        int control = via.PortB & 7;
        int previous = right ? _rightControl : _leftControl;
        if (right)
        {
            _rightControl = control;
        }
        else
        {
            _leftControl = control;
        }

        if ((control & 4) == 0)
        {
            if ((previous & 4) != 0)
            {
                ay.Reset();
            }
        }
        else if (control != previous)
        {
            if (control == 7)
            {
                ay.LatchAddress(via.PortA);
            }
            else if (control == 6)
            {
                ay.Write(via.PortA);
            }
        }

        via.PortAInput = control == 5 ? ay.Read() : (byte)255;
    }

    /// <inheritdoc/>
    Apple2SlotPage IApple2SlotCard.Page => Apple2SlotPage.Registers;

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPage(byte offset) => Read(offset);

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => Peek(offset);

    /// <inheritdoc/>
    void IApple2SlotCard.WritePage(byte offset, byte value) => Write(offset, value);
}
