// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM PC's 83-key keyboard and the shift register on the system board that takes its codes.
/// </summary>
/// <remarks>
///  <para>
///   From "Keyboard" and sheet 9 of the system board's diagrams in the <i>IBM Personal Computer Technical Reference</i>
///   (April 1983). The 1981 edition describes a keyboard that holds 20 codes and doesn't repeat its control keys.
///  </para>
///  <para>
///   A code comes in a bit at a time after a start bit, which sets off interrupt 1 when it reaches the register's end
///   and holds the data line, so that no other code comes.
///   Port <c>61h</c> bit 7 clears the register and the interrupt, and bit 6 while 0 holds the clock line.
///  </para>
///  <para>
///   A key sends its position's number when pressed and that with bit 7 when let go. The last one pressed repeats, the
///   shift keys too. The keyboard holds 16 codes, the last of them <c>FFh</c>, which the BIOS takes for an overrun, in
///   place of the code that would fill it. Holding the clock line low resets it, and it answers with <c>AAh</c> when its
///   test is over, as the BIOS's start expects.
///  </para>
///  <para>
///   IBM's manual gives no times. A code here takes 1 ms, a key repeats after half a second and then 10 times a second,
///   and a hold of 12 ms resets, for which the BIOS uses 20.
///  </para>
/// </remarks>
public sealed class PcKeyboard
{
    /// <summary>
    ///  The codes the keyboard holds.
    /// </summary>
    public const int BufferSize = 16;

    private const byte Passed = 0xAA;
    private const byte Overrun = 0xFF;

    private const int ClocksPerMillisecond = PcTiming.ClockHertz / 1000;
    private const int SendClocks = ClocksPerMillisecond;
    private const int ResetClocks = 12 * ClocksPerMillisecond;
    private const int TestClocks = 5 * ClocksPerMillisecond;
    private const int RepeatDelayClocks = 500 * ClocksPerMillisecond;
    private const int RepeatClocks = 100 * ClocksPerMillisecond;

    private readonly Queue<byte> _codes = [];
    private readonly bool[] _down = new bool[128];
    private bool _clear;
    private int _sending;
    private int _held;
    private int _testing;
    private int _repeating;
    private PcKey? _repeat;

    /// <summary>
    ///  Gets or sets the callback when a key changes.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets the register, as port <c>60h</c> reads it: 0 once cleared.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether a code has come and not been cleared: interrupt 1.
    /// </summary>
    public bool Interrupt { get; private set; }

    /// <summary>
    ///  Gets the codes the keyboard has still to send.
    /// </summary>
    public int Pending => _codes.Count;

    /// <summary>
    ///  Gets or sets whether the clock line is held low: port <c>61h</c> bit 6 is 0.
    /// </summary>
    internal bool HoldClock { get; set; }

    /// <summary>
    ///  Gets or sets port <c>61h</c> bit 7, which clears the code received while it is set.
    /// </summary>
    internal bool Clear
    {
        get => _clear;
        set
        {
            _clear = value;
            if (!value) { return; }
            Data = 0;
            Interrupt = false;
            _sending = 0;
        }
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(PcKey key) => _down[(int)key & 0x7F];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(PcKey key, bool down)
    {
        ref bool was = ref _down[(int)key & 0x7F];
        if (was == down) { return; }
        was = down;
        Add((byte)(down ? (byte)key : (byte)key | 0x80));
        if (down)
        {
            _repeat = key;
            _repeating = RepeatDelayClocks;
        }
        else if (_repeat == key)
        {
            _repeat = null;
        }

        Wake?.Invoke();
    }

    /// <summary>
    ///  Lets go of every key.
    /// </summary>
    public void ReleaseAll()
    {
        for (int code = 1; code < _down.Length; code++)
        {
            if (_down[code]) { SetKey((PcKey)code, down: false); }
        }
    }

    /// <summary>
    ///  Gets whether a clock could reset, repeat, or send a key code.
    /// </summary>
    internal bool IsActive => HoldClock
        ? _held < ResetClocks || _sending != 0
        : _held != 0 || _testing != 0 || _repeat.HasValue || _codes.Count != 0;

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        if (HoldClock)
        {
            _sending = 0;
            if (_held < ResetClocks && ++_held == ResetClocks)
            {
                _codes.Clear();
                _repeat = null;
                _testing = TestClocks;
            }

            return;
        }

        _held = 0;
        if (_testing != 0)
        {
            if (--_testing == 0) { _codes.Enqueue(Passed); }
            return;
        }

        if (_repeat is { } key && --_repeating <= 0)
        {
            _repeating = RepeatClocks;
            Add((byte)key);
        }

        if (_codes.Count == 0 || Interrupt || _clear) { return; }
        if (++_sending < SendClocks) { return; }
        _sending = 0;
        Data = _codes.Dequeue();
        Interrupt = true;
    }

    // The code that fills the last place is the overrun code instead.
    private void Add(byte code)
    {
        if (_codes.Count < BufferSize) { _codes.Enqueue(_codes.Count == BufferSize - 1 ? Overrun : code); }
    }
}
