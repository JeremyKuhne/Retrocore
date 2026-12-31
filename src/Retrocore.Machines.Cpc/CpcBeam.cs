// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  What the gate array makes of the 6845's syncs, and the beam of the monitor that follows them.
/// </summary>
/// <remarks>
///  <para>
///   From Longshot's <i>Amstrad CPC CRTC Compendium</i> (CC BY-NC-ND), 9.3, 14.3, 14.7 and 16.2. The gate array paints
///   black for as long as the 6845's horizontal sync lasts, from the fourth dot of the character that it is sending out,
///   and counts its microseconds: at the second it takes the new mode and starts the pulse to the monitor, which ends
///   at the sixth, or with the sync if that is sooner. It takes a mode written during the pulse at once. A vertical sync
///   has it paint black for 26 lines, which it counts as horizontal syncs end, and send the monitor's from the second to
///   the sixth, however long the 6845's lasts. Of the monitor's, <see cref="CpcMonitor"/> takes only the start.
///  </para>
/// </remarks>
internal struct CpcBeam
{
    /// <summary>
    ///  The dot of a character from which it is black, or no longer.
    /// </summary>
    public const int BlackDot = 3;

    /// <summary>
    ///  The dot from which it is when a write in the character starts or ends the sync, unless it is at its start.
    /// </summary>
    public const int LateBlackDot = 7;

    /// <summary>
    ///  The dot of a character from which it is in a new mode.
    /// </summary>
    public const int ModeDot = 4;

    /// <summary>
    ///  The dot from which a colour written in the character shows.
    /// </summary>
    public const int ColourDot = 8;

    private const int PulseStart = 2;
    private const int PulseEnd = 6;
    private const int BlackLines = 26;

    // How far into the character that ends it a short pulse goes on.
    private const int PulseTail = 2;

    private CpcMonitor _monitor;
    private bool _horizontalSync;
    private bool _verticalSync;

    // The microseconds of the horizontal sync, up to the end of the pulse, and the lines since the vertical sync.
    private int _characters;
    private int _lines;

    /// <summary>
    ///  Creates the beam, with no sync yet.
    /// </summary>
    public CpcBeam() => _characters = _lines = BlackLines;

    /// <summary>
    ///  Gets the dots since the line started.
    /// </summary>
    public readonly int Dot => _monitor.Dot;

    /// <summary>
    ///  Gets the lines since the frame started.
    /// </summary>
    public readonly int Line => _monitor.Line;

    /// <summary>
    ///  Gets or sets the character whose dots are going out.
    /// </summary>
    public CpcCharacter Shown { get; set; }

    /// <summary>
    ///  Gets or sets the mode that <see cref="Shown"/> started in.
    /// </summary>
    public int ShownMode { get; set; }

    /// <summary>
    ///  Gets or sets the character the 6845 is at, whose dots go out next.
    /// </summary>
    public CpcCharacter Next { get; set; }

    /// <summary>
    ///  Gets whether the character starts black.
    /// </summary>
    public bool StartsBlack { get; private set; }

    /// <summary>
    ///  Gets whether the character is black from <see cref="BlackDot"/> on.
    /// </summary>
    public bool IsBlack { get; private set; }

    /// <summary>
    ///  Gets whether the gate array takes a mode as it is written, as it does for as long as it sends the monitor's
    ///  horizontal pulse.
    /// </summary>
    public readonly bool TakesMode => _horizontalSync && _characters is >= PulseStart and < PulseEnd;

    // Whether the microseconds of a horizontal sync are being counted, up to the end of the pulse.
    private readonly bool IsCounting => _horizontalSync && _characters < PulseEnd;

    /// <summary>
    ///  Gets whether the beam has seen the 6845's last character and all it shows.
    /// </summary>
    /// <param name="crtc">The 6845.</param>
    /// <returns><see langword="true"/> if it has.</returns>
    public readonly bool HasSeen(Hd6845S crtc) => _horizontalSync == crtc.HorizontalSync
        && _verticalSync == crtc.VerticalSync
        && Next == new CpcCharacter(crtc);

    /// <summary>
    ///  Gets how many characters can be drawn together, as nothing changes in them but the address.
    /// </summary>
    /// <param name="crtc">The 6845.</param>
    /// <returns>The characters, or 0 if the next must be drawn by itself.</returns>
    public readonly int QuietCharacters(Hd6845S crtc)
    {
        if (!HasSeen(crtc) || StartsBlack != IsBlack || Next.EndsHalfway) { return 0; }
        int quiet = Math.Min(crtc.QuietCharacters, _monitor.CharactersInLine);
        return IsCounting ? Math.Min(quiet, (_characters < PulseStart ? PulseStart : PulseEnd) - _characters - 1) : quiet;
    }

    /// <summary>
    ///  Moves the beam on by characters in which nothing changes but the address.
    /// </summary>
    /// <param name="characters">The characters, at most <see cref="QuietCharacters"/>.</param>
    public void Skip(int characters)
    {
        _monitor.Move(characters);
        if (IsCounting) { _characters += characters; }
    }

    /// <summary>
    ///  Moves the beam on by a character.
    /// </summary>
    /// <param name="crtc">The 6845, which has started the character.</param>
    /// <returns>What happens in the character.</returns>
    public CpcBeamEvents Move(Hd6845S crtc)
    {
        CpcBeamEvents events = _monitor.Move(1) ? CpcBeamEvents.Frame : CpcBeamEvents.None;
        bool horizontal = crtc.HorizontalSync;
        bool vertical = crtc.VerticalSync;
        if (IsCounting)
        {
            _characters++;
            if (_characters == PulseStart) { events |= CpcBeamEvents.Mode; }
            if (_characters == PulseEnd)
            {
                _monitor.EndHorizontalPulse(0, (PulseEnd - PulseStart) * CpcMonitor.CharacterDots);
            }
        }

        StartsBlack = IsBlack;
        events |= ChangeSync(horizontal);

        // A horizontal sync that ends as the vertical one starts isn't one of its lines.
        if (vertical && !_verticalSync)
        {
            events |= CpcBeamEvents.VerticalSync;
            _lines = 0;
        }

        _verticalSync = vertical;
        IsBlack = horizontal || _lines < BlackLines;
        return events;
    }

    /// <summary>
    ///  Takes the 6845's horizontal sync as it is now.
    /// </summary>
    /// <param name="horizontal">Whether it is on.</param>
    /// <returns>What happens.</returns>
    public CpcBeamEvents ChangeSync(bool horizontal)
    {
        if (horizontal == _horizontalSync) { return CpcBeamEvents.None; }
        _horizontalSync = horizontal;
        IsBlack = true;
        if (horizontal)
        {
            _characters = 0;
            return CpcBeamEvents.None;
        }

        if (_characters is >= PulseStart and < PulseEnd)
        {
            int length = ((_characters - PulseStart) * CpcMonitor.CharacterDots) + PulseTail;
            _monitor.EndHorizontalPulse(-PulseTail, length);
        }

        CpcBeamEvents events = CpcBeamEvents.LineEnd;
        if (_lines < BlackLines && ++_lines == PulseStart && _monitor.StartVerticalPulse())
        {
            events |= CpcBeamEvents.Frame;
        }

        IsBlack = _lines < BlackLines;
        return events;
    }
}
