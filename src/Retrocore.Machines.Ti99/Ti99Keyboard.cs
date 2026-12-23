// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A's keyboard matrix, or the TI-99/4's, and its two joysticks, as the TMS 9901 scans them.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the console technical data's 9901 tables [3 A.5], the keyboard wiring matrix [9], the schematic's
///   sheet 3 [8] and the joystick port's pin assignments [10], numbered as in <c>docs/backlog/Ti99.md</c>. The 9901's
///   P2, P3 and P4 (P4 the most significant) select one of eight lines through a 74LS156: 0 to 5 are keyboard columns
///   (connector pins 12, 13, 14, 15, 9 and 8) and 6 and 7 the commons of joysticks A and B, the joystick port's pins 7
///   and 2 [8, sheet 3] [10]. The selected line is pulled low; a closed key or joystick switch pulls its row low, and
///   the rows are the 9901's INT3-INT10, read as CRU bits 3-10 [3 A.5]. Each row's keys in columns 0-5, then its
///   joystick switch:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     INT3: = . , M N /; fire.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT4: space L K J H ;; left.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT5: ENTER O I U Y P; right.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT6: (none) 9 8 7 6 0; down.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT7: FCTN 2 3 4 5 1; up.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT8: SHIFT S D F G A.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT9: CTRL W E R T Q.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT10: (none) X C V B Z.
///    </description>
///   </item>
///  </list>
///  <para>
///   Alpha Lock is on the INT7 row too, in a column of its own that P5 drives [9] [3 A.5], so the row reads it while P5
///   is low, whichever column is selected. <see cref="Apply"/> puts the rows on the 9901's pins: <see cref="Ti99Bus"/>
///   calls it around the 9901's CRU accesses, and the setters here do not, so until a machine also calls it when a key
///   changes, the 9901's interrupt inputs INT3-INT10 show the rows as of its last CRU access.
///  </para>
///  <para>
///   This model's reading: a port the 9901 has not made an output floats, and the 74LS156 takes it as high; keys down
///   in several rows and columns do not ghost through each other (no sneak paths); and a row reads low whenever a
///   switch closes it, so the analog contest on INT7 between Alpha Lock, with P5 driving high through its 470 Ω
///   resistor, and a joystick's up switch, pulling low through its driver transistor's resistors [8, sheet 3], is left
///   out: up reads low when its switch closes while its joystick's line is selected, whatever Alpha Lock and P5 do.
///  </para>
///  <para>
///   The TI-99/4's 40 keys are those of the GPL Programmer's Guide's figure D.1 [6]. No document here has their wiring;
///   it is what the console's own ROM makes of each line and row, with TI's dumps running (its key scan at <c>&gt;0480</c>
///   and the characters at <c>G&gt;1786</c> and <c>G&gt;17C6</c>). Its columns are 0 to 4, the joysticks lines 5 and 6
///   (<c>&gt;02AE</c>), and it has no FCTN, CTRL, Alpha Lock, or keys of their own for = , ; and /. Each row's keys in
///   columns 0-4, with the joysticks' switches on the same rows as the 99/4A's:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     INT3: ENTER . M N B.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT4: L K J H G.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT5: P O I U Y.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT6: 0 9 8 7 6.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT7: SHIFT Z X C V.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT8: space A S D F.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT9: Q W E R T.
///    </description>
///   </item>
///   <item>
///    <description>
///     INT10: 1 2 3 4 5.
///    </description>
///   </item>
///  </list>
/// </remarks>
public sealed class Ti99Keyboard
{
    /// <summary>
    ///  The 9901 interrupt input of the first row.
    /// </summary>
    public const int FirstRowInterrupt = 3;

    /// <summary>
    ///  The rows.
    /// </summary>
    public const int Rows = 8;

    /// <summary>
    ///  The 99/4A keyboard's columns; the lines after them are the joysticks'.
    /// </summary>
    public const int KeyColumns = 6;

    private const int SelectPort = 2;
    private const int AlphaLockPort = 5;
    private const int AlphaLockRow = 4;
    private const ushort RowPinsMask = 0xFF << FirstRowInterrupt;

    // The 99/4's keys, a row of the matrix after another, each in columns 0 to 4.
    private static readonly Ti99Key[] s_original =
    [
        Ti99Key.Enter, Ti99Key.Period, Ti99Key.M, Ti99Key.N, Ti99Key.B,
        Ti99Key.L, Ti99Key.K, Ti99Key.J, Ti99Key.H, Ti99Key.G,
        Ti99Key.P, Ti99Key.O, Ti99Key.I, Ti99Key.U, Ti99Key.Y,
        Ti99Key.D0, Ti99Key.D9, Ti99Key.D8, Ti99Key.D7, Ti99Key.D6,
        Ti99Key.Shift, Ti99Key.Z, Ti99Key.X, Ti99Key.C, Ti99Key.V,
        Ti99Key.Space, Ti99Key.A, Ti99Key.S, Ti99Key.D, Ti99Key.F,
        Ti99Key.Q, Ti99Key.W, Ti99Key.E, Ti99Key.R, Ti99Key.T,
        Ti99Key.D1, Ti99Key.D2, Ti99Key.D3, Ti99Key.D4, Ti99Key.D5
    ];

    private const int OriginalColumns = 5;

    // The rows each column or joystick line pulls low, a bit per row.
    private readonly byte[] _down = new byte[8];

    /// <summary>
    ///  Creates a keyboard with no key down.
    /// </summary>
    /// <param name="original">True for the TI-99/4's 40 keys, false for the 99/4A's.</param>
    public Ti99Keyboard(bool original = false) => IsOriginal = original;

    /// <summary>
    ///  Gets whether the keyboard is the TI-99/4's.
    /// </summary>
    public bool IsOriginal { get; }

    /// <summary>
    ///  Gets or sets whether Alpha Lock is down; it is a locking key. The 99/4 has none, and this does nothing there.
    /// </summary>
    public bool AlphaLock { get; set; }

    /// <summary>
    ///  Presses or releases a key; one the 99/4 lacks does nothing there.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(Ti99Key key, bool down)
    {
        if (Place(key) is not { } place) { return; }
        int bit = 1 << (place & 7);
        ref byte line = ref _down[place >> 3];
        line = (byte)(down ? line | bit : line & ~bit);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(Ti99Key key) => Place(key) is { } place && (_down[place >> 3] & (1 << (place & 7))) != 0;

    /// <summary>
    ///  Gets the lines, a bit each, that the program has read a row of since <see cref="ForgetReads"/>.
    /// </summary>
    public int LinesRead { get; private set; }

    /// <summary>
    ///  Starts <see cref="LinesRead"/> again with no lines.
    /// </summary>
    public void ForgetReads() => LinesRead = 0;

    /// <summary>
    ///  Notes that the program reads one of the 9901's inputs: one of the rows, INT3-INT10, reads the selected
    ///  line, except in clock mode, when those bits read the timer.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    /// <param name="input">The input's CRU bit.</param>
    internal void InputRead(Tms9901 psi, int input)
    {
        if (!psi.IsClockMode && input is >= FirstRowInterrupt and < FirstRowInterrupt + Rows)
        {
            LinesRead |= 1 << SelectedLine(psi);
        }
    }

    /// <summary>
    ///  Sets a joystick's switches.
    /// </summary>
    /// <param name="joystick">The joystick, 1 for joystick A or 2 for B.</param>
    /// <param name="state">The switches closed.</param>
    /// <exception cref="ArgumentOutOfRangeException">The joystick is not 1 or 2.</exception>
    public void SetJoystick(int joystick, Ti99Joystick state)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(joystick, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(joystick, 2);
        _down[(IsOriginal ? OriginalColumns : KeyColumns) + joystick - 1] = (byte)state;
    }

    /// <summary>
    ///  Releases every key and joystick switch; Alpha Lock stays as it is.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_down);

    /// <summary>
    ///  Gets the line P2-P4 select, 0 to 7.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    /// <returns>The line: 0-5 a keyboard column, 6 and 7 the joysticks, or the 99/4's 0-4, and 5 and 6.</returns>
    public static int SelectedLine(Tms9901 psi)
    {
        ArgumentNullException.ThrowIfNull(psi);
        return ((~psi.OutputPorts | psi.PortOutputs) >> SelectPort) & 7;
    }

    /// <summary>
    ///  Drives the 9901's INT3-INT10 pins from the keys down in the selected line, and Alpha Lock while P5 is low.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    public void Apply(Tms9901 psi)
    {
        ArgumentNullException.ThrowIfNull(psi);
        int highPorts = ~psi.OutputPorts | psi.PortOutputs;
        int low = _down[(highPorts >> SelectPort) & 7];
        if (AlphaLock && !IsOriginal && (highPorts & (1 << AlphaLockPort)) == 0)
        {
            low |= 1 << AlphaLockRow;
        }

        psi.SetInterruptPins(RowPinsMask, (ushort)~(low << FirstRowInterrupt));
    }

    // A key's line times 8, plus its row, or null for a key the keyboard lacks. A Ti99Key is its place on the 99/4A's.
    private int? Place(Ti99Key key)
    {
        if (!IsOriginal) { return (int)key; }
        int index = Array.IndexOf(s_original, key);
        return index < 0 ? null : (index % OriginalColumns << 3) + (index / OriginalColumns);
    }
}
