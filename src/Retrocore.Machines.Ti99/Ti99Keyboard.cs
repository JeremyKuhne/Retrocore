// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A's keyboard matrix and its two joysticks, as the TMS 9901 scans them.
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
    ///  The keyboard's columns; the lines after them are the joysticks'.
    /// </summary>
    public const int KeyColumns = 6;

    private const int SelectPort = 2;
    private const int AlphaLockPort = 5;
    private const int AlphaLockRow = 4;
    private const ushort RowPinsMask = 0xFF << FirstRowInterrupt;

    // The rows each column (0-5) or joystick line (6-7) pulls low, a bit per row.
    private readonly byte[] _down = new byte[8];

    /// <summary>
    ///  Gets or sets whether Alpha Lock is down; it is a locking key.
    /// </summary>
    public bool AlphaLock { get; set; }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(Ti99Key key, bool down) => Set((int)key >> 3, (int)key & 7, down);

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(Ti99Key key) => (_down[(int)key >> 3] & (1 << ((int)key & 7))) != 0;

    /// <summary>
    ///  Gets the line a key is on.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>The line, 0 to 5.</returns>
    public static int LineOf(Ti99Key key) => (int)key >> 3;

    /// <summary>
    ///  Gets the lines, a bit each, that the program has read a row of since <see cref="ForgetReads"/>.
    /// </summary>
    public int LinesRead { get; private set; }

    /// <summary>
    ///  Starts <see cref="LinesRead"/> again with no lines.
    /// </summary>
    public void ForgetReads() => LinesRead = 0;

    /// <summary>
    ///  Notes that the program reads one of the 9901's inputs: one of the rows, INT3-INT10, reads the selected line.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    /// <param name="input">The input's CRU bit.</param>
    internal void InputRead(Tms9901 psi, int input)
    {
        if (input is >= FirstRowInterrupt and < FirstRowInterrupt + Rows) { LinesRead |= 1 << SelectedLine(psi); }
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
        _down[KeyColumns + joystick - 1] = (byte)state;
    }

    /// <summary>
    ///  Releases every key and joystick switch; Alpha Lock stays as it is.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_down);

    /// <summary>
    ///  Gets the line P2-P4 select, 0 to 7.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    /// <returns>The line: 0-5 a keyboard column, 6 and 7 the joysticks.</returns>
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
        if (AlphaLock && (highPorts & (1 << AlphaLockPort)) == 0)
        {
            low |= 1 << AlphaLockRow;
        }

        psi.SetInterruptPins(RowPinsMask, (ushort)~(low << FirstRowInterrupt));
    }

    private void Set(int line, int row, bool down) =>
        _down[line] = (byte)(down ? _down[line] | (1 << row) : _down[line] & ~(1 << row));
}
