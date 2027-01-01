// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's keyboard: the 64's 64 keys in the 64's matrix (<see cref="Main"/>), the 24 keys on the VIC-IIe's K0-K2
///  lines (<see cref="C128Key"/>), and CAPS LOCK, which is not in the matrix.
/// </summary>
/// <remarks>
///  <para>
///   The guide's chapter 16 ("The C128 keyboard table"): CIA 1's port A drives columns C0-C7 and XSCAN's bits 0-2
///   (<c>$D02F</c>) drive K0-K2, and port B reads the rows R0-R7, so a pressed key on a K line pulls its row low while
///   that line is low. K0-K2 are the VIC-IIe's outputs, so a program that drives the rows and reads port A sees only
///   the 64's keys (inferred from their being outputs). CAPS LOCK is a locking key (the guide's table) on the 8502's
///   port bit 6, which reads 0 while it is down (<em>Mapping</em>'s <c>$01</c>). RESTORE and the 40/80 key are not in
///   the matrix either: RESTORE is <see cref="CommodoreKeyboard.Restore"/> and 40/80 is <see
///   cref="C128Mmu.Key4080Down"/>.
///  </para>
/// </remarks>
public sealed class C128Keyboard
{
    private readonly byte[] _extra = new byte[3];
    private int _extraVersion;

    /// <summary>
    ///  Creates a keyboard with every key up.
    /// </summary>
    /// <param name="cpuHertz">The machine's clock, which times typed keys in jiffies.</param>
    public C128Keyboard(double cpuHertz) => Main = new(cpuHertz, CommodoreKeyboardLayout.C64);

    /// <summary>
    ///  Gets the 64's keys, in the 64's places.
    /// </summary>
    public CommodoreKeyboard Main { get; }

    /// <summary>
    ///  Gets or sets whether CAPS LOCK is down (locked).
    /// </summary>
    public bool CapsLock { get; set; }

    /// <summary>
    ///  Gets a counter that changes whenever a key goes up or down, so the bus knows to read the matrix again.
    /// </summary>
    internal int Version => Main.Version + _extraVersion;

    /// <summary>
    ///  Presses or releases one of the 128's own keys.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void Set(C128Key key, bool pressed)
    {
        int line = (int)key >> 3;
        byte bit = (byte)(1 << ((int)key & 7));
        byte old = _extra[line];
        _extra[line] = pressed ? (byte)(old | bit) : (byte)(old & ~bit);
        if (_extra[line] != old)
        {
            _extraVersion++;
        }
    }

    /// <summary>
    ///  Gets whether one of the 128's own keys is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is pressed.</returns>
    public bool IsPressed(C128Key key) => (_extra[(int)key >> 3] & (1 << ((int)key & 7))) != 0;

    /// <summary>
    ///  Releases every key, unlocks CAPS LOCK, and forgets typed ones.
    /// </summary>
    public void Clear()
    {
        Main.Clear();
        _extra.AsSpan().Clear();
        _extraVersion++;
        CapsLock = false;
    }

    /// <summary>
    ///  Reads the rows: each bit low whose row has a pressed key in a column or K line driven low.
    /// </summary>
    /// <param name="columns">CIA 1's port A, a low bit driving its column.</param>
    /// <param name="keyLines">K0-K2 in bits 0-2, a low bit driving its line.</param>
    /// <returns>The rows' levels.</returns>
    internal byte ReadRows(byte columns, int keyLines)
    {
        int rows = 0;
        for (int line = 0; line < 3; line++)
        {
            if ((keyLines & (1 << line)) == 0)
            {
                rows |= _extra[line];
            }
        }

        return (byte)(Main.ReadRows(columns) & ~rows);
    }

    /// <summary>
    ///  Advances typing by one bus cycle.
    /// </summary>
    /// <param name="z80">Whether the Z80 runs, for CP/M, which reads the keyboard less often than the kernal.</param>
    /// <param name="full">Whether the kernal's buffer is full, so that a typed key waits.</param>
    internal void Tick(bool z80, bool full) => Main.Tick(slowly: z80, full);
}
