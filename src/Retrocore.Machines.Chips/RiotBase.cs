// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What MOS Technology's 6530 and 6532 share: RAM, two 8-bit ports with direction registers, and an interval timer
///  with a prescaler of 1, 8, 64 or 1024 clocks.
/// </summary>
/// <remarks>
///  <para>
///   Writing the timer loads it and starts it counting down at the prescaler's rate; the read value is the count.
///   Past zero it sets its interrupt flag and counts on at every clock, so a program can see how long ago it ran out.
///   Reading or writing the timer clears the flag, and an address bit chosen at the access enables or disables the
///   interrupt.
///  </para>
///  <para>
///   The timer runs lazily against a <see cref="CycleClock"/>: a register access or a reset catches it up to the
///   clock, the clocks between at once, and a look at the interrupt or the outputs does only once the timer is due to
///   run out. A chip built without a clock keeps its own, which <see cref="Tick"/> advances.
///  </para>
/// </remarks>
public abstract class RiotBase
{
    /// <summary>
    ///  The interrupt flag register's timer bit.
    /// </summary>
    public const byte TimerFlag = 0x80;

    /// <summary>
    ///  The interrupt flag register's PA7 edge bit, on the 6532.
    /// </summary>
    public const byte EdgeFlag = 0x40;

    private static readonly int[] s_shifts = [0, 3, 6, 10];

    private readonly byte[] _ram;
    private readonly CycleClock _clock;
    private readonly bool _ownsClock;
    private int _remaining;
    private int _shift;
    private bool _counting;
    private bool _timedOutNow;
    private bool _timerExpired;
    private uint _outputVersion;

    // The clock's count the timer has run to, and the count from which it next runs out.
    private long _cycle;
    private long _nextEvent;

    /// <summary>
    ///  Creates the chip, reset, on a clock of its own or a machine's.
    /// </summary>
    /// <param name="ramSize">The bytes of RAM: 64 on the 6530, 128 on the 6532.</param>
    /// <param name="clock">
    ///  The machine's clock, which the machine advances once a cycle, or null for the chip's own.
    /// </param>
    protected RiotBase(int ramSize, CycleClock? clock)
    {
        _ownsClock = clock is null;
        _clock = clock ?? new();
        _cycle = _clock.Cycles;
        _ram = new byte[ramSize];
        _shift = 10;
        _remaining = 256 << 10;
        _counting = true;
        Reset();
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets or sets the levels on port A's pins from outside.
    /// </summary>
    public byte PortAInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets the levels on port B's pins from outside.
    /// </summary>
    public byte PortBInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets port A's output register.
    /// </summary>
    public byte PortAData { get; private set; }

    /// <summary>
    ///  Gets port A's direction register: a set bit is an output.
    /// </summary>
    public byte PortADirection { get; private set; }

    /// <summary>
    ///  Gets port B's output register.
    /// </summary>
    public byte PortBData { get; private set; }

    /// <summary>
    ///  Gets port B's direction register: a set bit is an output.
    /// </summary>
    public byte PortBDirection { get; private set; }

    /// <summary>
    ///  Gets a count that changes whenever what the chip drives may have changed: <see cref="PortAOutput"/> or
    ///  <see cref="PortBOutput"/>, which on a 6530 carries the timer's interrupt on PB7.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that wires the outputs to other devices can skip doing so while the count is the one it last saw.
    ///   The count can change without an output changing, but an output never changes without the count.
    ///  </para>
    /// </remarks>
    public uint OutputVersion
    {
        get
        {
            SyncEvents();
            return _outputVersion;
        }
    }

    /// <summary>
    ///  Gets the clock's count from which the timer next runs out, which can change the interrupt and the outputs.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Until the clock reaches it, the interrupt, the outputs and <see cref="OutputVersion"/> stay as they are
    ///   unless a register access, a reset or PA7's edge changes them, which wakes the <see cref="CycleClock"/>.
    ///  </para>
    /// </remarks>
    public long NextEventCycle => _nextEvent;

    /// <summary>
    ///  Gets what port A drives: the output register on output pins, and high on input pins.
    /// </summary>
    public byte PortAOutput => (byte)((PortAData & PortADirection) | ~PortADirection);

    /// <summary>
    ///  Gets what port B drives: the output register on output pins, and high on input pins.
    /// </summary>
    public virtual byte PortBOutput => (byte)((PortBData & PortBDirection) | ~PortBDirection);

    /// <summary>
    ///  Gets whether the timer has run out since it was last read or written.
    /// </summary>
    public bool TimerExpired
    {
        get
        {
            SyncEvents();
            return _timerExpired;
        }
    }

    /// <summary>
    ///  Gets whether the timer's interrupt is enabled.
    /// </summary>
    public bool TimerInterruptEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the chip asserts its interrupt.
    /// </summary>
    public abstract bool InterruptRequested { get; }

    /// <summary>
    ///  Clears the ports' registers and the interrupt enables, as RESET does; RAM and the timer run on.
    /// </summary>
    public virtual void Reset()
    {
        Sync();
        PortAData = 0;
        PortADirection = 0;
        PortBData = 0;
        PortBDirection = 0;
        TimerInterruptEnabled = false;
        _outputVersion++;
        Changed();
    }

    /// <summary>
    ///  Advances the chip's own clock a clock, for a chip built without a machine's.
    /// </summary>
    /// <exception cref="InvalidOperationException">The chip runs on a machine's clock.</exception>
    public void Tick()
    {
        if (!_ownsClock)
        {
            throw new InvalidOperationException("A 6530 or 6532 on a machine's clock runs as that clock counts.");
        }

        _clock.Advance();
    }

    /// <summary>
    ///  Brings the timer to the clock, for a member that reads or changes it.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    protected void Sync()
    {
        long now = _clock.Cycles;
        if (now != _cycle)
        {
            CatchUp(now);
        }
    }

    /// <summary>
    ///  Finds the timer's next event after a register access or a pin changed the chip, and has the clock's machine
    ///  look at it now, as its interrupt or outputs may have changed.
    /// </summary>
    protected void Changed()
    {
        Schedule();
        _clock.Wake(_cycle);
    }

    // Brings the timer to the clock if it has run out since, for the interrupt and the outputs, which only that changes
    // between accesses.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void SyncEvents()
    {
        long now = _clock.Cycles;
        if (now >= _nextEvent)
        {
            CatchUp(now);
        }
    }

    // Runs the clocks from the chip's count to the clock's at once, as a clock at a time would: the count goes down,
    // and on reaching 0 the first time since a load sets the flag and goes on at every clock from 256, again and again.
    private void CatchUp(long now)
    {
        long clocks = now - _cycle;
        _cycle = now;
        _timedOutNow = false;
        long remaining = _remaining;
        if (clocks < remaining)
        {
            _remaining = (int)(remaining - clocks);
        }
        else
        {
            if (_counting)
            {
                _timerExpired = true;
                _counting = false;
                _outputVersion++;

                // A read in the clock that ran out does not clear the flag it set.
                _timedOutNow = clocks == remaining;
            }

            long after = (clocks - remaining) % 256;
            _remaining = (int)(256 - after);
        }

        Schedule();
        _clock.Wake(_nextEvent);
    }

    // The clock's count once the counting timer has run out, or never once it has.
    private void Schedule() => _nextEvent = _counting ? _cycle + _remaining : long.MaxValue;

    /// <summary>
    ///  Reads the timer as the CPU does, which clears its flag and sets whether it interrupts.
    /// </summary>
    /// <param name="interruptEnable">Whether the address enables the timer's interrupt.</param>
    /// <returns>The count.</returns>
    protected byte ReadTimer(bool interruptEnable)
    {
        byte value = PeekTimer();

        // A read can clear the timer's flag or change its interrupt's enable, which a 6530 drives on PB7.
        _outputVersion++;

        // A read in the clock the timer runs out does not clear the flag it sets.
        if (!_timedOutNow)
        {
            _timerExpired = false;
            if (!_counting) { Start(value); }
        }

        TimerInterruptEnabled = interruptEnable;
        return value;
    }

    /// <summary>
    ///  Reads the timer's count without side effects.
    /// </summary>
    /// <returns>The count.</returns>
    protected byte PeekTimer()
    {
        int shift = _counting ? _shift : 0;
        int value = _remaining >> shift;
        return (byte)((_remaining & ((1 << shift) - 1)) != 0 ? value : value - 1);
    }

    /// <summary>
    ///  Loads the timer and starts it, as a write does.
    /// </summary>
    /// <param name="prescaler">The address's low two bits: 1, 8, 64 or 1024 clocks a count.</param>
    /// <param name="value">The count.</param>
    /// <param name="interruptEnable">Whether the address enables the timer's interrupt.</param>
    protected void WriteTimer(int prescaler, byte value, bool interruptEnable)
    {
        _shift = s_shifts[prescaler & 3];
        Start(value);
        _timerExpired = false;
        TimerInterruptEnabled = interruptEnable;
        _outputVersion++;
    }

    /// <summary>
    ///  Reads a port or direction register.
    /// </summary>
    /// <param name="register">0 port A, 1 its direction, 2 port B, 3 its direction.</param>
    /// <returns>The value.</returns>
    protected virtual byte ReadPort(int register) => (register & 3) switch
    {
        0 => (byte)((PortAData & PortADirection) | (PortAInput & ~PortADirection)),
        1 => PortADirection,
        2 => (byte)((PortBData & PortBDirection) | (PortBInput & ~PortBDirection)),
        _ => PortBDirection
    };

    /// <summary>
    ///  Writes a port or direction register.
    /// </summary>
    /// <param name="register">0 port A, 1 its direction, 2 port B, 3 its direction.</param>
    /// <param name="value">The value.</param>
    protected virtual void WritePort(int register, byte value)
    {
        _outputVersion++;
        switch (register & 3)
        {
            case 0:
                PortAData = value;
                break;
            case 1:
                PortADirection = value;
                break;
            case 2:
                PortBData = value;
                break;
            default:
                PortBDirection = value;
                break;
        }
    }

    // Counts the value down at the prescaler's rate, the first count one clock long.
    private void Start(byte value)
    {
        _counting = true;
        _remaining = (value << _shift) + 1;
    }
}
