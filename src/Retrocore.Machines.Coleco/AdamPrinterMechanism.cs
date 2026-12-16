// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Touki.Text;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Adam printer's mechanism: the daisy wheel and the carriage on their stepper motors, the platen on its DC motor
///  with a detent switch, and the hammer, and the page it types.
/// </summary>
/// <remarks>
///  <para>
///   Worked out from what the printer's firmware does, since MAME's <c>printer.cpp</c> leaves the mechanism out (each
///   motor step there toggles its sensor). The firmware drives each stepper two phases at a time, rotating the four
///   phases one place per step. It homes the wheel by stepping it forward until its home switch closes, and counts
///   that place 5 of the wheel's 96; it homes the carriage by stepping right until the left margin switch opens, then
///   left until it closes, and counts that place column 1, two steps a column. It turns the platen until its detent
///   switch opens, then until it closes again, then brakes: a half line, so a line feed turns it twice and a vertical
///   tab once (the firmware turns it a half line as it starts, too). The hammer's solenoid fires with the wheel and
///   carriage still, and types the petal before it where the carriage is.
///  </para>
///  <para>
///   The petals, in the firmware's order from place 0, are the 96 characters from the space to DEL; the firmware
///   never fires the hammer at the space but for an escape, which leaves a blank, and on the page a blank leaves what
///   is under it. The platen's speed is a
///   guess, a half line for every <see cref="HalfLineCycles"/> E cycles it is driven, within the firmware's two-second
///   limit. The page has a line for every two half lines the platen has turned since the printer was made.
///  </para>
/// </remarks>
public sealed class AdamPrinterMechanism
{
    /// <summary>
    ///  The daisy wheel's petals, from its place 0 in the direction the firmware turns it forward.
    /// </summary>
    public const string Wheel =
        "w\x7f ,W.MZBFCA:RSETHONILDUGYPQKJV;X1234056789-$+#%={>]~['_`<)|(*@\\^?/}!&\"mjvgxdlbcorneaithsfpuqkyz";

    /// <summary>
    ///  The E cycles the platen is driven to turn it a half line, from one detent to the next.
    /// </summary>
    public const int HalfLineCycles = 20_000;

    // The wheel's home switch is closed at this place.
    private const int WheelHome = 5;

    // The carriage's left margin switch is closed at this step and left of it: column 1.
    private const int MarginStep = 2;

    // The detent switch is closed for this many E cycles of driving after each detent.
    private const int DetentCycles = 2_000;

    private readonly SortedDictionary<int, SortedDictionary<int, char>> _page = [];
    private int _wheel;
    private int _carriage = MarginStep;
    private long _platen;
    private bool _platenDriven;
    private bool _hammer;

    /// <summary>
    ///  Gets the wheel's place, 0 to 95.
    /// </summary>
    public int WheelPlace => _wheel;

    /// <summary>
    ///  Gets the carriage's place in motor steps, two a column; the left margin is <c>2</c>.
    /// </summary>
    public int CarriageStep => _carriage;

    /// <summary>
    ///  Gets the half lines the platen has turned since the printer was made, to the nearest detent.
    /// </summary>
    public int HalfLines => (int)((_platen + (HalfLineCycles / 2)) / HalfLineCycles);

    /// <summary>
    ///  Gets the page's line the platen is at, from 0: every two half lines.
    /// </summary>
    public int Line => HalfLines / 2;

    /// <summary>
    ///  Gets how many characters the hammer has typed.
    /// </summary>
    public int Strikes { get; private set; }

    /// <summary>
    ///  Gets or sets what is told of each character typed: its line, its column from 1, and the character.
    /// </summary>
    internal Action<int, int, char>? Struck { get; set; }

    /// <summary>
    ///  Gets the switches as port 4 reads them: bit 4 the left margin, bit 5 the platen's detent, bit 6 the wheel's
    ///  home, each high when closed.
    /// </summary>
    public byte Switches
    {
        get
        {
            int margin = _carriage <= MarginStep ? 0x10 : 0;
            int detent = _platen % HalfLineCycles < DetentCycles ? 0x20 : 0;
            int home = _wheel == WheelHome ? 0x40 : 0;
            return (byte)(margin | detent | home);
        }
    }

    /// <summary>
    ///  Gets the page typed so far, as text: a line for each line of paper, a space where nothing is typed, and on
    ///  a place typed over, the last character typed there other than a blank.
    /// </summary>
    public string Text
    {
        get
        {
            if (_page.Count == 0) { return string.Empty; }

            using ValueStringBuilder text = new(stackalloc char[256]);
            int last = _page.Keys.Max();
            for (int line = 0; line <= last; line++)
            {
                if (_page.TryGetValue(line, out SortedDictionary<int, char>? columns))
                {
                    int column = 1;
                    foreach ((int at, char character) in columns)
                    {
                        text.Append(' ', at - column);
                        text.Append(character);
                        column = at + 1;
                    }
                }

                if (line < last) { text.Append('\n'); }
            }

            return text.ToString();
        }
    }

    /// <summary>
    ///  Sets the stepper motors' phases from port 1: the carriage's in the low four bits, the wheel's in the high four.
    ///  A pattern rotated one place up from the last steps a motor forward, one place down back.
    /// </summary>
    /// <param name="old">The port's last level.</param>
    /// <param name="level">Its new level.</param>
    internal void SetPhases(byte old, byte level)
    {
        _carriage += PhaseStep(old & 0x0F, level & 0x0F);
        _wheel = (_wheel + PhaseStep(old >> 4, level >> 4) + Wheel.Length) % Wheel.Length;
    }

    /// <summary>
    ///  Sets the solenoids and the platen motor from port 4's low four bits, each active low: bit 0 the hammer, bit 1
    ///  the ribbon advance, bit 2 the platen motor's drive and bit 3 its brake.
    /// </summary>
    /// <param name="level">The port's level.</param>
    internal void SetSolenoids(byte level)
    {
        bool hammer = (level & 0x01) == 0;
        if (hammer && !_hammer) { Strike(); }

        _hammer = hammer;
        _platenDriven = (level & 0x0C) == 0x08;
    }

    /// <summary>
    ///  Runs one E cycle: the platen turns while it is driven.
    /// </summary>
    internal void Step()
    {
        if (_platenDriven) { _platen++; }
    }

    // A pattern rotated up one place is a step forward, down one a step back; any other change moves nothing.
    private static int PhaseStep(int old, int phases)
    {
        if (phases == old) { return 0; }

        if (phases == (((old << 1) | (old >> 3)) & 0x0F)) { return 1; }

        return phases == (((old >> 1) | (old << 3)) & 0x0F) ? -1 : 0;
    }

    private void Strike()
    {
        int column = (_carriage + 1) / 2;
        if (!_page.TryGetValue(Line, out SortedDictionary<int, char>? columns))
        {
            columns = [];
            _page[Line] = columns;
        }

        column = Math.Max(column, 1);
        char character = Wheel[_wheel];
        if (character != ' ' || !columns.ContainsKey(column)) { columns[column] = character; }

        Strikes++;
        Struck?.Invoke(Line, column, character);
    }
}
