// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  One of a 6526 CIA's two interval timers: its latch, its counter, and the delays between a control register write
///  and the counter.
/// </summary>
/// <remarks>
///  <para>
///   A start or stop takes effect two cycles after the write, counting the write's own cycle as the first, through
///   <c>_started</c> and <c>_counting</c>. A load requested in one cycle reaches the counter in the next, which does
///   not count. A count while the counter is 0 is the underflow, which reloads it from the latch instead of counting,
///   so the counter shows 0 for a cycle and a latch of N underflows every N + 1 counts.
///  </para>
/// </remarks>
internal sealed class Cia6526Timer
{
    /// <summary>
    ///  The control register's START bit.
    /// </summary>
    internal const byte Start = 1;

    // The control register's OUTMODE bit: PB6 or PB7 toggles on each underflow rather than pulsing for a cycle.
    private const byte OutputToggles = 4;

    // The control register's RUNMODE bit: an underflow stops the timer.
    private const byte OneShot = 8;

    private bool _started;
    private bool _counting;
    private bool _loading;
    private bool _pulse;

    /// <summary>
    ///  Gets or sets the latch, which the counter reloads from.
    /// </summary>
    public ushort Latch { get; set; }

    /// <summary>
    ///  Gets the counter.
    /// </summary>
    public ushort Counter { get; private set; }

    /// <summary>
    ///  Gets or sets whether a write asked for the latch to be loaded into the counter, which the next cycle does.
    /// </summary>
    public bool LoadRequested { get; set; }

    /// <summary>
    ///  Gets or sets the toggling output, which a start sets high and each underflow inverts.
    /// </summary>
    public bool Toggle { get; set; }

    /// <summary>
    ///  The timer's output on PB6 or PB7: the toggle, or a pulse high for the underflow's cycle.
    /// </summary>
    /// <param name="control">The timer's control register.</param>
    /// <returns>The output's level.</returns>
    public bool Output(byte control) => (control & OutputToggles) != 0 ? Toggle : _pulse;

    /// <summary>
    ///  Gets whether the counter counts its source this cycle: a start took effect and no stop has yet.
    /// </summary>
    public bool Counting => _counting;

    /// <summary>
    ///  Gets whether a cycle leaves the timer as it is but for counting down: no start, stop or load under way, and no
    ///  underflow's pulse to end.
    /// </summary>
    /// <param name="control">The timer's control register.</param>
    /// <returns>Whether the timer is settled.</returns>
    public bool Settled(byte control) =>
        !_loading && !LoadRequested && !_pulse && _counting == _started && _started == ((control & Start) != 0);

    /// <summary>
    ///  Counts down some cycles' worth at once, for a settled timer counting every cycle, short of its underflow.
    /// </summary>
    /// <param name="cycles">The counts, no more than <see cref="Counter"/>.</param>
    public void CountDown(long cycles) => Counter = (ushort)(Counter - cycles);

    /// <summary>
    ///  Completes one cycle: a start or stop written two cycles ago takes effect, a load requested last cycle reaches
    ///  the counter, and the counter counts if it may.
    /// </summary>
    /// <param name="control">The timer's control register, whose START bit a one-shot underflow clears.</param>
    /// <param name="source">
    ///  Whether the timer's input counts in this cycle: φ2, a CNT edge, or timer A's underflow.
    /// </param>
    /// <returns>Whether the counter underflowed.</returns>
    public bool Tick(ref byte control, bool source)
    {
        bool count = _counting && source;
        _counting = _started;
        _started = (control & Start) != 0;
        _pulse = false;
        if (_loading)
        {
            Counter = Latch;
            _loading = false;
            count = false;
        }

        if (LoadRequested)
        {
            _loading = true;
            LoadRequested = false;
        }

        if (!count)
        {
            return false;
        }

        if (Counter != 0)
        {
            Counter--;
            return false;
        }

        Counter = Latch;
        _pulse = true;
        Toggle = !Toggle;
        if ((control & OneShot) != 0)
        {
            control &= unchecked((byte)~Start);
            _started = _counting = false;
        }

        return true;
    }

    /// <summary>
    ///  Sets the latch and counter to $FFFF and stops the timer.
    /// </summary>
    public void Reset()
    {
        Latch = Counter = ushort.MaxValue;
        _started = _counting = _loading = _pulse = LoadRequested = false;
        Toggle = false;
    }
}
