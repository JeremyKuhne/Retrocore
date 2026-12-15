// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision hand controller: a joystick, two fire buttons and a 12-key keypad, read in two halves.
/// </summary>
/// <remarks>
///  <para>
///   A write to ports <c>$80</c>-<c>$9F</c> selects the keypad half of both controllers, and to <c>$C0</c>-<c>$DF</c>
///   the joystick half. Every line reads 0 while held. The joystick half: bit 0 up, 1 right, 2 down, 3 left, 6 the
///   left fire button. The keypad half: bits 0-3 the key's code, bit 6 the right fire button. Bits 4 and 5 read 1,
///   and bit 7 (the spinner's, which this controller doesn't have) 0.
///  </para>
///  <para>
///   The keypad's keys pull its four lines low in a pattern, so a key's code is the lines left high: 0 <c>$A</c>,
///   1 <c>$D</c>, 2 <c>$7</c>, 3 <c>$C</c>, 4 <c>$2</c>, 5 <c>$3</c>, 6 <c>$E</c>, 7 <c>$5</c>, 8 <c>$1</c>,
///   9 <c>$B</c>, <c>*</c> <c>$9</c> and <c>#</c> <c>$6</c>, and <c>$F</c> with none held. Two keys held together
///   read as the lines both leave high, as MAME has them.
///  </para>
/// </remarks>
public sealed class ColecoController
{
    // Each keypad key's code, Key0 to Pound.
    private static readonly byte[] s_keyCodes =
        [0x0A, 0x0D, 0x07, 0x0C, 0x02, 0x03, 0x0E, 0x05, 0x01, 0x0B, 0x09, 0x06];

    private uint _held;
    private ColecoButton? _typed;

    /// <summary>
    ///  Holds a button or key down.
    /// </summary>
    /// <param name="button">The button.</param>
    public void Press(ColecoButton button) => _held |= Bit(button);

    /// <summary>
    ///  Lets go of a button or key.
    /// </summary>
    /// <param name="button">The button.</param>
    public void Release(ColecoButton button) => _held &= ~Bit(button);

    /// <summary>
    ///  Lets go of everything.
    /// </summary>
    public void ReleaseAll() => _held = 0;

    /// <summary>
    ///  Gets whether a button or key is held.
    /// </summary>
    /// <param name="button">The button.</param>
    /// <returns>Whether it is held.</returns>
    public bool IsPressed(ColecoButton button) => (Held & Bit(button)) != 0 || _typed == button;

    /// <summary>
    ///  Gets or sets the buttons held, each <see cref="ColecoButton"/> its bit (<c>1 &lt;&lt; button</c>), all at once:
    ///  a host that reads its input on a thread of its own sets them in one write, which the machine's thread reads
    ///  whole.
    /// </summary>
    public uint Held
    {
        get => Volatile.Read(ref _held);
        set => Volatile.Write(ref _held, value);
    }

    /// <summary>
    ///  Gets or sets the keypad key a typed key holds, apart from <see cref="Held"/>, so that neither lets go of the
    ///  other's; or null.
    /// </summary>
    public ColecoButton? TypedKey
    {
        get => _typed;
        set => _typed = value;
    }

    /// <summary>
    ///  Reads the half the port selects.
    /// </summary>
    /// <param name="keypad">Whether the keypad half is selected, else the joystick half.</param>
    /// <returns>The byte the Z80 reads.</returns>
    public byte Read(bool keypad)
    {
        int value = 0x7F;
        if (keypad)
        {
            int code = 0x0F;
            for (int key = 0; key < s_keyCodes.Length; key++)
            {
                if (IsPressed(ColecoButton.Key0 + key)) { code &= s_keyCodes[key]; }
            }

            value = 0x70 | code;
            if (IsPressed(ColecoButton.RightFire)) { value &= ~0x40; }
            return (byte)value;
        }

        if (IsPressed(ColecoButton.Up)) { value &= ~0x01; }
        if (IsPressed(ColecoButton.Right)) { value &= ~0x02; }
        if (IsPressed(ColecoButton.Down)) { value &= ~0x04; }
        if (IsPressed(ColecoButton.Left)) { value &= ~0x08; }
        if (IsPressed(ColecoButton.LeftFire)) { value &= ~0x40; }
        return (byte)value;
    }

    private static uint Bit(ColecoButton button)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)button, (uint)ColecoButton.Pound, nameof(button));
        return 1u << (int)button;
    }
}
