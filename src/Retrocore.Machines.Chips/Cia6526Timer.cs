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
///   <c>_started</c> and <c>_counting</c>, and so does a change between counting φ2 and the other input, through
///   <c>_cycles1</c> and <c>_cycles2</c>. A load requested in one cycle reaches the counter in the next, and the
///   cycle after loads the latch again rather than counting. The counter at 0 after a cycle's count is the underflow
///   when the timer counts in the next cycle, through <c>_counting</c> and the input a cycle ahead (<c>_cycles1</c>,
///   <c>_event1</c>), while the count takes the input from two cycles before (<c>_cycles2</c>, <c>_event2</c>): it
///   reloads the latch in place of showing 0, so a latch of N underflows every N + 1 cycles, and a timer that will
///   not count next rests at 0.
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
    private bool _loaded;
    private bool _oneShot;
    private bool _cycles1;
    private bool _cycles2;
    private bool _event1;
    private bool _event2;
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
    ///  Whether a cycle leaves the timer as it is but for counting down: no start, stop or load under way, no
    ///  underflow's pulse to end, no CNT edge or timer A underflow on its way, and RUNMODE and the input as they were.
    /// </summary>
    /// <param name="control">The timer's control register.</param>
    /// <param name="cycles">Whether the control register chooses φ2.</param>
    /// <returns>Whether the timer is settled.</returns>
    public bool Settled(byte control, bool cycles)
    {
        bool steady = !_loading && !_loaded && !LoadRequested && !_pulse && !_event1 && !_event2;
        steady = steady && _cycles1 == cycles && _cycles2 == cycles;
        bool runMode = _oneShot == ((control & OneShot) != 0);
        return steady && runMode && _counting == _started && _started == ((control & Start) != 0);
    }

    /// <summary>
    ///  Counts down some cycles' worth at once, for a settled timer counting every cycle, short of its underflow.
    /// </summary>
    /// <param name="cycles">The counts, no more than <see cref="Counter"/>.</param>
    public void CountDown(long cycles) => Counter = (ushort)(Counter - cycles);

    /// <summary>
    ///  Takes a settled, continuous timer, whose count is no more than its latch, through its whole turns: the latch and
    ///  one more cycle each, which bring it back to the same count.
    /// </summary>
    /// <param name="cycles">The most cycles to take.</param>
    /// <returns>The cycles taken.</returns>
    public long GoRound(long cycles)
    {
        int turn = Latch + 1;
        long turns = cycles / turn;
        Toggle ^= (turns & 1) != 0;
        return turns * turn;
    }

    /// <summary>
    ///  Completes one cycle: a start or stop written two cycles ago takes effect, a load requested last cycle reaches
    ///  the counter, and the counter counts if it may.
    /// </summary>
    /// <param name="control">The timer's control register, whose START bit a one-shot underflow clears.</param>
    /// <param name="cycles">
    ///  Whether the control register chooses φ2, every cycle, which the timer counts two cycles on.
    /// </param>
    /// <param name="input">
    ///  Whether the timer's other input, a CNT edge or timer A's underflow, came this cycle; it counts two cycles on.
    /// </param>
    /// <returns>Whether the counter underflowed.</returns>
    public bool Tick(ref byte control, bool cycles, bool input)
    {
        // The input, φ2 or the other, is chosen two cycles ahead, as a start or stop is.
        bool source = _cycles2 || _event2;
        bool sourceNext = _cycles1 || _event1;
        _cycles2 = _cycles1;
        _cycles1 = cycles;
        _event2 = _event1;
        _event1 = input;

        // The cycle after a load, forced or an underflow's, loads the latch again rather than counting, so a latch
        // written in it reaches the counter.
        bool reload = _loaded;
        bool count = _counting && source && !reload;
        _loaded = false;

        // An underflow stops the timer if RUNMODE is one-shot either before this cycle's write or after it.
        bool oneShot = _oneShot || (control & OneShot) != 0;
        _oneShot = (control & OneShot) != 0;
        _counting = _started;
        _started = (control & Start) != 0;
        _pulse = false;
        bool load = _loading;
        _loading = false;
        if (LoadRequested)
        {
            _loading = true;
            LoadRequested = false;
        }

        // The counter, after this cycle's count, at 0 is the underflow when the timer counts in the next cycle: it
        // reloads the latch in place of showing 0, even in a cycle a load reaches the counter. A timer stopping, or
        // waiting on CNT or timer A, rests at 0 until then. A load's own cycle does not otherwise count.
        ushort value = Counter;
        if (reload)
        {
            value = Latch;
        }
        else if (count && value > 0)
        {
            value--;
        }

        bool underflow = value == 0 && _counting && sourceNext;
        Counter = underflow || load ? Latch : value;
        _loaded |= underflow || load;

        if (!underflow)
        {
            return false;
        }

        _pulse = true;
        Toggle = !Toggle;
        if (oneShot)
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
        _started = _counting = _loading = _loaded = _oneShot = _event1 = _event2 = _pulse = LoadRequested = false;

        // A cleared control register chooses φ2.
        _cycles1 = _cycles2 = true;
        Toggle = false;
    }
}
