// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  IMSAI's PIC-8 priority interrupt and clock board: an Intel 8214, which turns the bus's eight vectored interrupt
///  lines into <c>RST</c> instructions, and an interval clock.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the board's section of the <i>IMSAI 8080 User Manual</i> (pages 10-1 to 10-20) and the 8214's in
///   Intel's <i>8080 Microcomputer Systems User's Manual</i> (98-153B, pages 5-153 to 5-157).
///  </para>
///  <para>
///   One output port controls it. Bits 0 to 2 are the current priority, complemented: only a request of a higher level
///   interrupts, and 7 is the highest. Bit 3 at 0 turns that comparison off, so a request of any level does, 0 included.
///   Bits 4 to 6 each start one of three interval rates, and bit 7 drives a transistor for the user's circuit. Level
///   <c>n</c> restarts at <c>n * 8</c>. A request that ends before it interrupts is lost. One that interrupts is
///   held until the CPU acknowledges it, and no other follows or replaces it until the port is written again.
///  </para>
///  <para>
///   The user manual says the opposite of bit 3: that a 1 overrides the comparison. The 8214's input is active low, and
///   IMSAI's own CP/M writes $09 for "AS THO A LEVEL 6 INT IS RUNNING", with "CHANNEL 7 IS LEFT ACTIVE", so its page
///   10-13 is taken for a mistake.
///  </para>
///  <para>
///   The clock's request alternates: a period's end asks for an interrupt, and the next takes the request away if it
///   has not interrupted. Any acknowledge clears it. The three rates' gates are taken to be ORed, from the board's
///   parts (a 7400 and a 7410) and from the manual's example of two at once.
///  </para>
/// </remarks>
public sealed class ImsaiPic8
{
    /// <summary>
    ///  The port IMSAI's software expects the board at; its jumpers can give any other.
    /// </summary>
    public const byte Port = 0xF7;

    // The clock chain's first stages divide the 2 MHz clock by 200.
    private const int CyclesPerTenthMillisecond = 200;

    private const byte InterruptAcknowledge = 0x01;
    private const byte StopReset = 0xC7;

    private readonly int[] _periods;
    private readonly int _intervalLevel;
    private readonly int _longest;

    private byte _control;
    private bool _disabled = true;
    private bool _requests;
    private bool _acknowledges;
    private int _level;
    private int _clock;
    private bool _clocked;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="levels">What its jumpers put on which interrupt level.</param>
    /// <param name="intervals">The three interval rates that bits 4 to 6 start.</param>
    internal ImsaiPic8(ImsaiInterruptLevels levels, IReadOnlyList<int> intervals)
    {
        _intervalLevel = levels.Interval;
        _periods = [.. intervals.Select(tenths => tenths * CyclesPerTenthMillisecond)];
        _longest = Intervals[^1] * CyclesPerTenthMillisecond;
    }

    /// <summary>
    ///  Gets the interval rates the jumpers offer, in tenths of a millisecond.
    /// </summary>
    public static IReadOnlyList<int> Intervals { get; } = [1, 2, 10, 20, 100, 200, 1000, 2000, 10_000];

    /// <summary>
    ///  Gets whether the interval clock requests an interrupt.
    /// </summary>
    public bool IntervalRequests { get; private set; }

    /// <summary>
    ///  Gets whether the transistor that bit 7 drives conducts.
    /// </summary>
    public bool OutputOn => (_control & 0x80) != 0;

    /// <summary>
    ///  Writes the board's port.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void Write(byte value)
    {
        _control = value;
        _disabled = false;
    }

    /// <summary>
    ///  Advances the board one CPU cycle, after the CPU's.
    /// </summary>
    /// <param name="processor">The CPU, whose INT line the board drives.</param>
    /// <param name="lines">The bus's vectored interrupt lines that ask, bit 0 for level 0.</param>
    internal void Tick(I8080Processor<ImsaiBus> processor, int lines)
    {
        TickClock();
        if (IntervalRequests) { lines |= 1 << _intervalLevel; }
        if (lines != 0 && !_disabled) { Compare(int.Log2(lines)); }

        // The acknowledge reads the restart, and ends the request with its strobe. The panel can hold it by READY, and
        // the restart then stays.
        bool acknowledges = processor.IsAddressOut && (processor.CycleStatus & InterruptAcknowledge) != 0;
        bool begins = acknowledges && !_acknowledges;
        _acknowledges = acknowledges;
        if (begins)
        {
            processor.InterruptData = _requests ? (byte)(StopReset | (_level << 3)) : (byte)0xFF;
            _requests = false;
            IntervalRequests = false;
        }

        bool asks = (processor.Signals & I8080Signals.InterruptRequest) != 0;
        if (asks != _requests) { processor.Signals ^= I8080Signals.InterruptRequest; }
    }

    // The 8214's comparator, whose output latches the request and its level until the acknowledge. Only a write
    // to the port lets it latch another, in its place if it still waits.
    private void Compare(int level)
    {
        int current = ~_control & 0x07;
        bool compares = (_control & 0x08) != 0;
        if (compares && level <= current) { return; }
        _level = level;
        _requests = true;
        _disabled = true;
    }

    private void TickClock()
    {
        _clock++;
        if (_clock == _longest) { _clock = 0; }

        // Each rate is high for the first half of its period.
        bool clocked = false;
        for (int rate = 0; rate < _periods.Length; rate++)
        {
            clocked |= (_control & (0x10 << rate)) != 0 && _clock % _periods[rate] < _periods[rate] / 2;
        }

        if (clocked && !_clocked) { IntervalRequests = !IntervalRequests; }
        _clocked = clocked;
    }
}
