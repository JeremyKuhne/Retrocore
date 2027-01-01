// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM PC's 83-key keyboard, or the 101-key one of the PC XT of 1986, and the shift register on the system board that
///  takes its codes.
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
///  <para>
///   The 101-key keyboard is from "101/102-Key Keyboard" in the <i>IBM Personal Computer XT and Portable Personal Computer
///   Technical Reference</i> (6280089, March 1986), with its times. F11 and F12 have codes of their own. The other keys
///   that it adds send <c>E0h</c> and the code of the key they stand for, and Pause those of Ctrl and Num Lock, with
///   the codes of a shift key going up or down around it, so that an older BIOS or
///   program takes them for that key. A sequence that has no room for all of its codes is lost and leaves the overrun code
///   in its place. Such a key repeats its own two codes, without the shift's.
///  </para>
/// </remarks>
/// <param name="model">The keyboard.</param>
public sealed partial class PcKeyboard(PcKeyboardModel model = PcKeyboardModel.Keys83)
{
    /// <summary>
    ///  The codes the keyboard holds.
    /// </summary>
    public const int BufferSize = 16;

    private const byte Passed = 0xAA;
    private const byte Overrun = 0xFF;

    private const int ClocksPerMillisecond = PcTiming.ClockHertz / 1000;
    private const int SendClocks = ClocksPerMillisecond;
    private const int RepeatDelayClocks = 500 * ClocksPerMillisecond;

    private const byte Extended = 0xE0;
    private const byte PauseStart = 0xE1;
    private const byte Up = 0x80;

    // The manuals' times: the 101-key keyboard's test takes 300 to 500 ms, and it repeats 10.9 times a second.
    private readonly int _resetClocks = (model == PcKeyboardModel.Keys101 ? 25 : 24) * ClocksPerMillisecond / 2;
    private readonly int _testClocks = (model == PcKeyboardModel.Keys101 ? 400 : 5) * ClocksPerMillisecond;
    private readonly int _repeatClocks = model == PcKeyboardModel.Keys101
        ? ClocksPerMillisecond * 10_000 / 109
        : 100 * ClocksPerMillisecond;

    private readonly Queue<byte> _codes = [];
    private readonly bool[] _down = new bool[256];
    private bool _numLock;
    private bool _isOverrun;
    private bool _clear;
    private int _sending;
    private int _held;
    private int _testing;
    private int _repeating;
    private PcKey? _repeat;

    /// <summary>
    ///  Gets which keyboard this is.
    /// </summary>
    public PcKeyboardModel Model => model;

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
    public bool IsDown(PcKey key) => _down[(int)key];

    /// <summary>
    ///  Gets whether the keyboard has a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it has it.</returns>
    public bool Has(PcKey key) =>
        key is >= PcKey.Escape and <= PcKey.KeypadPeriod || (model == PcKeyboardModel.Keys101 && Enum.IsDefined(key));

    /// <summary>
    ///  Presses or lets go of a key. One the keyboard doesn't have does nothing.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(PcKey key, bool down)
    {
        ref bool was = ref _down[(int)key];
        if (was == down || !Has(key)) { return; }
        was = down;
        if (down && key == PcKey.NumLock) { _numLock = !_numLock; }
        if (model == PcKeyboardModel.Keys101)
        {
            Span<byte> codes = stackalloc byte[MostCodes];
            AddAll(codes[..Codes(key, down, codes)]);
        }
        else
        {
            Add((byte)(down ? (byte)key : (byte)key | Up));
        }

        if (down && key == PcKey.Pause)
        {
            _repeat = null;
        }
        else if (down)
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
        ? _held < _resetClocks || _sending != 0
        : _held != 0 || _testing != 0 || _repeat.HasValue || _codes.Count != 0;

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        if (HoldClock)
        {
            _sending = 0;
            if (_held < _resetClocks && ++_held == _resetClocks)
            {
                _codes.Clear();
                _isOverrun = false;
                _numLock = false;
                _repeat = null;
                _testing = _testClocks;
            }

            return;
        }

        _held = 0;
        if (_testing != 0)
        {
            if (--_testing != 0) { return; }

            // The 101-key keyboard looks at its keys only from here on.
            if (model == PcKeyboardModel.Keys101)
            {
                _codes.Clear();
                _isOverrun = false;
                _numLock = false;
            }

            _codes.Enqueue(Passed);
            return;
        }

        if (_repeat is { } key && --_repeating <= 0)
        {
            _repeating = _repeatClocks;
            Repeat(key);
        }

        if (_codes.Count == 0 || Interrupt || _clear) { return; }
        if (++_sending < SendClocks) { return; }
        _sending = 0;
        Data = _codes.Dequeue();
        _isOverrun &= _codes.Count >= BufferSize;
        Interrupt = true;
    }

    // The 101-key keyboard keeps only the first code of a key held while the machine takes none.
    private void Repeat(PcKey key)
    {
        if (model == PcKeyboardModel.Keys83)
        {
            Add((byte)key);
            return;
        }

        if (_codes.Count != 0) { return; }
        byte code = (byte)key;
        if (key == PcKey.PrintScreenKey && IsAltDown)
        {
            AddAll([SystemRequest]);
        }
        else if (code < Up)
        {
            AddAll([code]);
        }
        else
        {
            AddAll([Extended, (byte)(code & ~Up)]);
        }
    }

    // The code that fills the last place is the overrun code instead.
    private void Add(byte code)
    {
        if (_codes.Count < BufferSize) { _codes.Enqueue(_codes.Count == BufferSize - 1 ? Overrun : code); }
    }

    private void AddAll(ReadOnlySpan<byte> codes)
    {
        if (_isOverrun) { return; }
        if (_codes.Count + codes.Length > BufferSize)
        {
            _isOverrun = true;
            _codes.Enqueue(Overrun);
            return;
        }

        foreach (byte code in codes) { _codes.Enqueue(code); }
    }
}
