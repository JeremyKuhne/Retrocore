// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Apple Desktop Bus keyboard: the key transitions of register 0 and the modifiers of register 2.
/// </summary>
/// <remarks>
///  <para>
///   From the <em>Guide to the Macintosh Family Hardware</em>, second edition (1990), Tables 8-7 and 8-8 and Figure
///   8-9, whose key codes the Apple IIGS keyboard shares, and the excerpts of Apple's keyboard specification in its
///   <em>Freeport</em> documentation (December 1986). The Reset key's code, <c>$7F</c>, fills both halves of register
///   0, as the Apple IIGS's microcontroller looks for it.
///  </para>
///  <para>
///   Not modeled: the specification's two-key lockout, by which a third key held with two others is not seen.
///  </para>
/// </remarks>
public sealed class AdbKeyboard : AdbDevice
{
    /// <summary>
    ///  The Return key's code.
    /// </summary>
    public const byte Return = 0x24;

    /// <summary>
    ///  The space bar's code.
    /// </summary>
    public const byte Space = 0x31;

    /// <summary>
    ///  The Delete key's code.
    /// </summary>
    public const byte Delete = 0x33;

    /// <summary>
    ///  The left arrow's code.
    /// </summary>
    public const byte LeftArrow = 0x3B;

    /// <summary>
    ///  The right arrow's code.
    /// </summary>
    public const byte RightArrow = 0x3C;

    /// <summary>
    ///  The down arrow's code.
    /// </summary>
    public const byte DownArrow = 0x3D;

    /// <summary>
    ///  The up arrow's code.
    /// </summary>
    public const byte UpArrow = 0x3E;

    /// <summary>
    ///  The Escape key's code.
    /// </summary>
    public const byte Escape = 0x35;

    /// <summary>
    ///  The Control key's code.
    /// </summary>
    public const byte Control = 0x36;

    /// <summary>
    ///  The Command key's code; on the Apple IIGS it is also Open Apple.
    /// </summary>
    public const byte Command = 0x37;

    /// <summary>
    ///  The Shift key's code.
    /// </summary>
    public const byte Shift = 0x38;

    /// <summary>
    ///  The Caps Lock key's code.
    /// </summary>
    public const byte CapsLock = 0x39;

    /// <summary>
    ///  The Option key's code.
    /// </summary>
    public const byte Option = 0x3A;

    /// <summary>
    ///  The Reset key's code.
    /// </summary>
    public const byte ResetKey = 0x7F;

    private const byte Released = 0x80;
    private const byte NoKey = 0xFF;

    // In the order of register 2's bits, from bit 8 up; Delete is the next.
    private static readonly byte[] s_modifiers = [Command, Option, Shift, Control, ResetKey, CapsLock];
    private readonly bool[] _down = new bool[128];
    private readonly Queue<byte> _transitions = [];
    private int _sending;

    /// <summary>
    ///  Creates the keyboard.
    /// </summary>
    public AdbKeyboard()
        : base(address: 2)
    {
    }

    /// <summary>
    ///  Gets whether no key is down, and the host has been told of all that were. What the keyboard does on the bus then
    ///  leaves the keys as they are.
    /// </summary>
    public bool IsQuiet => _transitions.Count == 0 && !_down.AsSpan().Contains(value: true);

    /// <inheritdoc/>
    protected override bool HasData => _transitions.Count != 0;

    /// <inheritdoc/>
    protected override bool Activated => _down[Command];

    /// <inheritdoc/>
    protected override bool ExceptionalEvent => _down[ResetKey];

    /// <summary>
    ///  Presses or releases a key. Nothing happens if it is so already.
    /// </summary>
    /// <param name="key">The key's code.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(byte key, bool down)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(key, 0x7F);
        if (_down[key] == down) { return; }

        Changing?.Invoke();
        _down[key] = down;
        _transitions.Enqueue((byte)(down ? key : key | Released));
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key's code.</param>
    /// <returns><see langword="true"/> if it is.</returns>
    public bool IsDown(byte key) => _down[key];

    /// <inheritdoc/>
    internal override void CopyFrom(AdbDevice other)
    {
        // The keys aren't copied: both keyboards are quiet.
        base.CopyFrom(other);
        if (other is AdbKeyboard keyboard) { _sending = keyboard._sending; }
    }

    /// <inheritdoc/>
    protected override int Talk(int register, Span<byte> data)
    {
        switch (register)
        {
            case 0 when _transitions.Count != 0:
                TalkKeys(data);
                return 2;
            case 2:
                data[0] = Modifiers;
                data[1] = 0xFF;
                return 2;
            default:
                return 0;
        }
    }

    /// <inheritdoc/>
    protected override void Sent(int register)
    {
        if (register != 0) { return; }
        for (; _sending > 0 && _transitions.Count != 0; _sending--) { _transitions.Dequeue(); }
    }

    /// <summary>
    ///  Drops the transitions waiting to be sent, and sends the keys that are down again, the modifiers first, as the
    ///  keyboard is to look at those first (specification, 7.2.3).
    /// </summary>
    protected override void Flush()
    {
        _transitions.Clear();
        _sending = 0;
        foreach (byte key in s_modifiers)
        {
            if (_down[key]) { _transitions.Enqueue(key); }
        }

        for (byte key = 0; key < _down.Length; key++)
        {
            if (_down[key] && !s_modifiers.Contains(key)) { _transitions.Enqueue(key); }
        }
    }

    // Register 2's high byte, whose bits are 0 for the keys that are down.
    private byte Modifiers
    {
        get
        {
            int bits = _down[Delete] ? 0xBF : 0xFF;
            for (int i = 0; i < s_modifiers.Length; i++)
            {
                if (_down[s_modifiers[i]]) { bits &= ~(1 << i); }
            }

            return (byte)bits;
        }
    }

    // Two transitions, or one and $FF; the Reset key's goes alone, twice.
    private void TalkKeys(Span<byte> data)
    {
        byte first = _transitions.Peek();
        data[0] = first;
        data[1] = NoKey;
        _sending = 1;
        if ((first & 0x7F) == ResetKey)
        {
            data[1] = first;
        }
        else if (_transitions.Count > 1 && _transitions.ElementAt(1) is byte second && (second & 0x7F) != ResetKey)
        {
            data[1] = second;
            _sending = 2;
        }
    }
}
