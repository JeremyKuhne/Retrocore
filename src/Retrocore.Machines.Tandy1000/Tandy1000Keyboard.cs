// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's keyboard and the interface that takes its serial codes: ports <c>60h</c> and <c>61h</c> bit 7.
/// </summary>
/// <remarks>
///  <para>
///   From "Keyboard Data" in the <i>Tandy 1000 Service Manual</i> and "Keyboard Assembly" in the <i>Tandy 1000 SX
///   Technical Reference Manual</i>. The keyboard sends each code as eight bits and an end bit, which latches the code,
///   interrupts and holds BUSY so that no other code comes. Port <c>61h</c> bit 7 clears the code and the interrupt,
///   and holds BUSY itself while it is 1.
///  </para>
///  <para>
///   Every key makes a code and breaks with <c>80h</c> more. CAPS and NUM LOCK alternate instead, a make on one press
///   and a break on the next, and send nothing when let go. A key held for a second repeats its make code every 66 to
///   111 ms, here 88, but SHIFT, CTRL, CAPS, ENTER and NUM LOCK don't. ALT isn't among the exceptions, so it repeats.
///  </para>
///  <para>
///   The manual's timing chart gives only the shortest times a code's bits may take; a code here takes a millisecond.
///   How many codes the keyboard itself remembers isn't given either, so this one never loses a press or a release.
///  </para>
/// </remarks>
public sealed class Tandy1000Keyboard
{
    private const int DotsPerMillisecond = 14_318;
    private const int SendDots = DotsPerMillisecond;
    private const int RepeatDelayDots = 1000 * DotsPerMillisecond;
    private const int RepeatDots = 88 * DotsPerMillisecond;

    private readonly Queue<byte> _codes = [];
    private readonly bool[] _down = new bool[128];
    private bool _capsLocked;
    private bool _numLocked;
    private bool _clear;
    private int _sending;
    private int _repeating;
    private Tandy1000Key? _repeat;

    /// <summary>
    ///  Gets or sets the callback when a code is queued.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets the code received, as port <c>60h</c> reads it: 0 once cleared.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether a code has come and not been cleared: interrupt 1.
    /// </summary>
    public bool Interrupt { get; private set; }

    /// <summary>
    ///  Gets whether NUM LOCK has been pressed on, so the keypad has its digits.
    /// </summary>
    public bool NumLocked => _numLocked;

    /// <summary>
    ///  Gets the codes the keyboard has still to send.
    /// </summary>
    public int Pending => _codes.Count;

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
    public bool IsDown(Tandy1000Key key) => _down[(int)key & 0x7F];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(Tandy1000Key key, bool down)
    {
        ref bool was = ref _down[(int)key & 0x7F];
        if (was == down) { return; }
        was = down;

        switch (key)
        {
            case Tandy1000Key.CapsLock:
                Alternate(ref _capsLocked, key, down);
                return;
            case Tandy1000Key.NumLock:
                Alternate(ref _numLocked, key, down);
                return;
        }

        _codes.Enqueue((byte)(down ? (byte)key : (byte)key | 0x80));
        if (down)
        {
            _repeat = Repeats(key) ? key : null;
            _repeating = RepeatDelayDots;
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
            if (_down[code]) { SetKey((Tandy1000Key)code, down: false); }
        }
    }

    /// <summary>
    ///  Gets whether a key code is waiting to be sent or repeated.
    /// </summary>
    internal bool IsActive => _repeat.HasValue || _codes.Count != 0;

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        if (_repeat is { } key && (_repeating -= dots) <= 0)
        {
            // A repeat the computer isn't taking is dropped, so a busy program doesn't find a pile of them.
            _repeating += RepeatDots;
            if (_codes.Count == 0) { _codes.Enqueue((byte)key); }
        }

        if (_codes.Count == 0 || Interrupt || _clear) { return; }
        _sending += dots;
        if (_sending < SendDots) { return; }
        _sending = 0;
        Data = _codes.Dequeue();
        Interrupt = true;
    }

    private static bool Repeats(Tandy1000Key key) => key switch
    {
        Tandy1000Key.LeftShift or Tandy1000Key.RightShift or Tandy1000Key.Control => false,
        Tandy1000Key.Enter or Tandy1000Key.KeypadEnter => false,
        _ => true
    };

    private void Alternate(ref bool locked, Tandy1000Key key, bool down)
    {
        if (!down) { return; }
        locked = !locked;
        _codes.Enqueue((byte)(locked ? (byte)key : (byte)key | 0x80));
        Wake?.Invoke();
    }
}
