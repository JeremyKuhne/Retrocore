// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  Where the beam of a CPC's monitor is: its two oscillators, which the gate array's composite sync keeps in step.
/// </summary>
/// <remarks>
///  <para>
///   The horizontal oscillator makes a line of 64 microseconds by itself. A comparator holds each pulse of the sync
///   against the middle of the retrace: what comes before it pulls one way and what comes after it the other, so a
///   pulse pulls by how far its middle is off, and at most by its length. The pulls of a line go through a filter to
///   the length of the lines after it. So the picture slides over some lines to where a moved sync puts it, takes the
///   middle of two that alternate, stays where it was without one, and is pulled aside by a second pulse in a line.
///  </para>
///  <para>
///   How far and how fast is measured from the photographs of a real CPC and its monitor that Longshot published with
///   the SHAKER tests, and is approximate. A second pulse 8 to 12 microseconds before the line's own holds the picture
///   5/8 of the way to where the first could pull no harder, and so does one 29 after; one 7 to 19 after pulls a little
///   harder than the first can, and the picture never settles; one 31 after does nothing; and of several, the last
///   before the line's own counts. That a shorter pulse centres the picture on itself, half a microsecond to the right
///   for each one less, and that one of a few dots does nothing are from his <i>Amstrad CPC CRTC Compendium</i>
///   (CC BY-NC-ND), 14.4 and 15.1.
///  </para>
/// </remarks>
internal struct CpcMonitor
{
    /// <summary>
    ///  The dots of a microsecond, each as wide as a pixel of mode 2.
    /// </summary>
    public const int CharacterDots = 16;

    // Positions are in parts of a dot, so that a small pull isn't lost.
    private const int Parts = 256;
    private const int CharacterParts = CharacterDots * Parts;
    private const int LineParts = 64 * CharacterParts;

    // The middle of a pulse of 4 microseconds, which starts 2 after the 6845's sync, from the start of the line.
    private const int PulseMiddle = 4 * CharacterParts;

    // From how far off a pulse isn't near the retrace, and how far after it the pull starts to go and is gone.
    private const int Near = 4 * CharacterParts;
    private const int LateFade = 26 * CharacterParts;
    private const int LateEnd = 31 * CharacterParts;

    // The pull of a line that has no pulse near the retrace, and whose last one elsewhere has no pull of its own. Without
    // it a line's only pulse would never be found there.
    private const int LeastPull = 8 * Parts;

    // The vertical oscillator: the fewest lines after which a sync restarts it, and the lines it makes without one.
    private const int LeastLines = 200;
    private const int MostLines = 400;

    private int _position;

    // The pulls of this line's pulses near the retrace, that of the last one elsewhere, whether there was one of each
    // (elsewhere, then near), what the filter holds, and what that adds to the line.
    private int _pulls;
    private int _strayPull;
    private bool _hasStray;
    private bool _hasNear;
    private int _filter;
    private int _correction;

    /// <summary>
    ///  Gets the dots since the line started, which is as the 6845's horizontal sync starts when the two are in step.
    /// </summary>
    public readonly int Dot => (_position + (Parts / 2)) / Parts;

    /// <summary>
    ///  Gets the lines since the frame started, which is as the 6845's vertical sync does in the firmware's picture.
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets the whole characters left before the line ends.
    /// </summary>
    public readonly int CharactersInLine => (LineParts + _correction - 1 - _position) / CharacterParts;

    /// <summary>
    ///  Moves the beam on by characters.
    /// </summary>
    /// <param name="characters">The characters, at most <see cref="CharactersInLine"/> and one more.</param>
    /// <returns>Whether a frame started.</returns>
    public bool Move(int characters)
    {
        _position += characters * CharacterParts;
        if (_position < LineParts + _correction) { return false; }
        _position -= LineParts + _correction;
        _pulls += _hasStray && !_hasNear && Math.Abs(_strayPull) < 2 ? LeastPull : _strayPull;
        _hasStray = _hasNear = false;
        if (Math.Abs(_pulls) <= Parts && Math.Abs(_filter) <= Parts)
        {
            // In step: take what is left at once.
            _filter = 0;
            _correction = _pulls / 2;
        }
        else
        {
            _filter = (_filter + _pulls) / 2;
            _correction = _filter / 8;
        }

        _pulls = _strayPull = 0;
        if (++Line < MostLines) { return false; }
        Line = 0;
        return true;
    }

    /// <summary>
    ///  Takes a pulse of horizontal sync as it ends.
    /// </summary>
    /// <param name="ago">The dots since it ended.</param>
    /// <param name="length">Its length in dots.</param>
    public void EndHorizontalPulse(int ago, int length)
    {
        if (length < CharacterDots / 2) { return; }
        int most = length * Parts;
        int error = _position - (ago * Parts) - (most / 2) - PulseMiddle;
        if (error >= LineParts / 2) { error -= LineParts; }
        if (Math.Abs(error) <= Near)
        {
            _hasNear = true;
            _pulls += Math.Clamp(error * 2, -most, most);
            return;
        }

        _hasStray = true;
        _strayPull = error switch
        {
            < 0 => -most * 5 / 8,
            < LateFade => most * 33 / 32,
            < LateEnd => (int)((long)most * (LateEnd - error) / (LateEnd - LateFade)),
            _ => 0
        };
    }

    /// <summary>
    ///  Takes the start of the vertical sync, which starts a frame unless one has only just started.
    /// </summary>
    /// <returns>Whether it did.</returns>
    public bool StartVerticalPulse()
    {
        if (Line < LeastLines) { return false; }

        // The gate array sends it as the second line's horizontal sync ends.
        Line = 2;
        return true;
    }
}
