// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mk68901
{
    /// <summary>
    ///  A timer: a prescaler, a down counter and its data register, the time constant.
    /// </summary>
    /// <param name="channel">The timer's interrupt channel.</param>
    /// <param name="line">For timers A and B, the line whose edge bit and channel the timer's input uses.</param>
    private sealed class Timer(int channel, int line)
    {
        // The timer clocks in a count, by the low three bits of a timer's control (figures 12 and 14).
        private static ReadOnlySpan<byte> Prescales => [0, 4, 10, 16, 50, 64, 100, 200];

        /// <summary>
        ///  The control value of the event count mode; those above it are the pulse width mode's.
        /// </summary>
        internal const int EventCount = 8;

        // The counter while no prescaler drives it, 1 to 256.
        private int _counter = 256;

        // With a prescaler, the timer clocks the timer still has to run to its time-out, from which its counter follows.
        private long _remaining;
        private int _prescale;
        private byte _data;

        /// <summary>
        ///  Gets the timer's interrupt channel.
        /// </summary>
        internal int Channel { get; } = channel;

        /// <summary>
        ///  Gets the mode and prescale, as the control register's bits have them.
        /// </summary>
        internal int Control { get; private set; }

        /// <summary>
        ///  Gets or sets the level on the timer's input.
        /// </summary>
        internal bool Input { get; set; }

        /// <summary>
        ///  Gets or sets whether the input was at its active level when the chip last looked.
        /// </summary>
        internal bool Active
        {
            get;
            set
            {
                field = value;
                DropPartialCount();
            }
        }

        /// <summary>
        ///  Gets or sets the level on the timer's output.
        /// </summary>
        internal bool Output { get; set; }

        /// <summary>
        ///  Gets whether the timer is in the pulse width measurement mode.
        /// </summary>
        internal bool IsPulseWidth => Control > EventCount;

        /// <summary>
        ///  Gets the main counter, 1 to 256; 256 reads as 0.
        /// </summary>
        internal int Counter => _prescale == 0 ? _counter : (int)((_remaining + _prescale - 1) / _prescale);

        /// <summary>
        ///  Gets the timer clocks from one time-out to the next, or 0 while the timer isn't running.
        /// </summary>
        internal long Period => IsRunning ? (long)Reload * _prescale : 0;

        /// <summary>
        ///  Gets the timer clocks to the next time-out, <see cref="long.MaxValue"/> while the timer isn't running.
        /// </summary>
        internal long ClocksToTimeout => IsRunning ? _remaining : long.MaxValue;

        private bool IsRunning => _prescale != 0 && (!IsPulseWidth || Active);

        private int Reload => _data == 0 ? 256 : _data;

        /// <summary>
        ///  Gets whether the input is at the level its line's edge bit makes active: high for 1, low for 0.
        /// </summary>
        /// <param name="activeEdge">The active edge register.</param>
        /// <returns>Whether it is.</returns>
        internal bool InputIsActive(byte activeEdge) => Input == ((activeEdge & (1 << line)) != 0);

        /// <summary>
        ///  Sets the mode and prescale. The counter keeps its value; a new prescale, in the model's reading, starts from
        ///  a whole count, where the data sheet only bounds the first time-out.
        /// </summary>
        /// <param name="control">The control bits.</param>
        internal void SetControl(int control)
        {
            int counter = Counter;
            int prescale = Prescales[control & 7];
            Control = control;
            if (prescale == _prescale)
            {
                DropPartialCount();
                return;
            }

            _prescale = prescale;
            _counter = counter;
            _remaining = (long)counter * prescale;
        }

        /// <summary>
        ///  Writes the data register, and the counter too while the timer is stopped, by its control or, in the pulse
        ///  width mode, by its input.
        /// </summary>
        /// <param name="value">The value.</param>
        internal void SetData(byte value)
        {
            _data = value;
            if (Control == 0) { _counter = Reload; }
            else if (IsPulseWidth && !Active) { _remaining = (long)Reload * _prescale; }
        }

        // A stopped timer loses the prescaler's part of a count.
        private void DropPartialCount()
        {
            if (!IsRunning) { _remaining = (long)Counter * _prescale; }
        }

        /// <summary>
        ///  Counts once: at 1 the counter reloads from the data register and the timer times out.
        /// </summary>
        /// <returns>Whether it timed out.</returns>
        internal bool Count()
        {
            if (--_counter != 0) { return false; }
            _counter = Reload;
            Output = !Output;
            return true;
        }

        /// <summary>
        ///  Runs timer clocks.
        /// </summary>
        /// <param name="clocks">The clocks.</param>
        /// <returns>The time-outs in them.</returns>
        internal long Advance(long clocks)
        {
            if (!IsRunning) { return 0; }
            if (clocks < _remaining)
            {
                _remaining -= clocks;
                return 0;
            }

            long period = Period;
            long after = clocks - _remaining;
            long timeouts = 1 + (after / period);
            _remaining = period - (after % period);
            if ((timeouts & 1) != 0) { Output = !Output; }
            return timeouts;
        }
    }
}
