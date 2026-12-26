// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intel 8253 programmable interval timer, or the 8254 that followed it: three 16-bit counters, each with a clock,
///  a gate and an output.
/// </summary>
/// <remarks>
///  <para>
///   Registers, by A1 and A0: 0 to 2 the counters and 3 the control register, which is only written. A control word's
///   bits 7 and 6 name the counter, 5 and 4 which of its bytes the program reads and writes (1 the low, 2 the high, 3
///   the low and then the high), 3 to 1 the mode and 0 whether it counts in decimal; with bits 5 and 4 clear it latches
///   the counter's count for the reads after it. The 8254 adds the read-back command, bits 7 and 6 both set, which
///   latches the count and the status of any of the counters. The 8253 takes no notice of that one, which its data
///   sheet calls illegal.
///  </para>
///  <para>
///   The first count after a control word reaches the counter on the clock after its last byte is written, or in modes 1
///   and 5 on the clock after the gate next rises, and only the clocks after that count. In modes 0, 1, 4 and 5 a later
///   one does the same; in mode 2 it waits for the end of the period and in mode 3 of the half, unless the gate rises
///   first.
///   All this is from Intel's data sheets, <i>8253/8253-5 Programmable Interval Timer</i> (November 1986) and the 8254's
///   in the <i>Microprocessor and Peripheral Handbook</i> (1989), whose fuller account of the modes stands for the
///   8253's too where that one is silent. They differ in mode 3's odd counts, which read differently but give the same
///   output, and in what the first byte of a mode 0 count does to the output.
///  </para>
/// </remarks>
public sealed class Pit8253
{
    /// <summary>
    ///  The counters.
    /// </summary>
    public const int CounterCount = 3;

    private readonly Pit8253Counter[] _counters;
    private int _quiet;
    private int _startOfQuiet;
    private bool _wiringDirty = true;

    /// <summary>
    ///  Creates the timer, its gates high and no counter programmed.
    /// </summary>
    /// <param name="is8254">Whether the timer is an 8254.</param>
    public Pit8253(bool is8254 = false)
    {
        Is8254 = is8254;
        _counters = [new(is8254), new(is8254), new(is8254)];
    }

    /// <summary>
    ///  Gets whether the timer is an 8254.
    /// </summary>
    public bool Is8254 { get; }

    /// <summary>
    ///  Gets the level of a counter's output. One that has not been programmed, whose output the data sheets leave
    ///  undefined, is low.
    /// </summary>
    /// <param name="counter">The counter, 0-2.</param>
    /// <returns>Whether the output is high.</returns>
    public bool Output(int counter) => _counters[counter].Output;

    /// <summary>
    ///  Gets the level of a counter's gate.
    /// </summary>
    /// <param name="counter">The counter, 0-2.</param>
    /// <returns>Whether the gate is high.</returns>
    public bool Gate(int counter) => _counters[counter].Gate;

    /// <summary>
    ///  Sets the level of a counter's gate.
    /// </summary>
    /// <param name="counter">The counter, 0-2.</param>
    /// <param name="level">Whether the gate is high.</param>
    public void SetGate(int counter, bool level)
    {
        EndQuietRun();
        _counters[counter].SetGate(level);
    }

    /// <summary>
    ///  Runs one clock pulse of a counter.
    /// </summary>
    /// <param name="counter">The counter, 0-2.</param>
    public void Clock(int counter)
    {
        if (!_wiringDirty) { EndQuietRun(); }
        _counters[counter].Clock();
    }

    /// <summary>
    ///  Runs one clock on all three counters.
    /// </summary>
    /// <returns>
    ///  Whether to sample outputs, because they changed or an intervening write or clock may have changed them.
    /// </returns>
    public bool Clock()
    {
        if (_quiet == 0) { return ClockEvent(); }
        _quiet--;
        return false;
    }

    private bool ClockEvent()
    {
        Settle();
        int levels = Levels;
        _counters[0].Clock();
        _counters[1].Clock();
        _counters[2].Clock();
        _quiet = _startOfQuiet = Math.Min(
            _counters[0].PrepareQuietClocks(),
            Math.Min(_counters[1].PrepareQuietClocks(), _counters[2].PrepareQuietClocks()));

        bool changed = _wiringDirty || levels != Levels;
        _wiringDirty = false;
        return changed;
    }

    private int Levels => (_counters[0].Output ? 1 : 0) | (_counters[1].Output ? 2 : 0) | (_counters[2].Output ? 4 : 0);

    private void Settle()
    {
        int elapsed = _startOfQuiet - _quiet;
        if (elapsed == 0) { return; }
        _counters[0].SettleQuietClocks(elapsed);
        _counters[1].SettleQuietClocks(elapsed);
        _counters[2].SettleQuietClocks(elapsed);
        _startOfQuiet = _quiet;
    }

    private void EndQuietRun()
    {
        Settle();
        _quiet = _startOfQuiet = 0;
        _wiringDirty = true;
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register; only bits 0 and 1 count.</param>
    /// <returns>
    ///  The next byte of the counter's latched status or count, or else of the count it has now; <c>$FF</c> for the control
    ///  register, which drives nothing.
    /// </returns>
    public byte Read(int register)
    {
        Settle();
        return (register & 3) == 3 ? (byte)0xFF : _counters[register & 3].Read();
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read, without unlatching it or going on to the next byte.
    /// </summary>
    /// <param name="register">The register; only bits 0 and 1 count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(int register)
    {
        Settle();
        return (register & 3) == 3 ? (byte)0xFF : _counters[register & 3].Peek();
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register; only bits 0 and 1 count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        EndQuietRun();
        if ((register & 3) != 3)
        {
            _counters[register & 3].Write(value);
            return;
        }

        int select = value >> 6;
        if (select != 3)
        {
            _counters[select].Control((byte)(value & 0x3F));
            return;
        }

        if (!Is8254) { return; }
        for (int counter = 0; counter < CounterCount; counter++)
        {
            if ((value & (2 << counter)) == 0) { continue; }
            if ((value & 0x20) == 0) { _counters[counter].LatchCount(); }
            if ((value & 0x10) == 0) { _counters[counter].LatchStatus(); }
        }
    }
}
