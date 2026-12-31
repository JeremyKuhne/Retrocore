// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The part of the Atari ST's GLUE that counts the video's lines and frames: when the display is enabled, the sync
///  mode, and the horizontal and vertical blanking interrupts.
/// </summary>
/// <remarks>
///  <para>
///   Everything is in clocks of the 68000, about 125 ns. Atari's timing charts [1] give a line of the 60 Hz color
///   monitor 508 clocks: 84 blank, a border of 48, the display's 320 and a border of 56, with the sync pulse 8 clocks
///   into the blanking; and a frame of 263 lines, with 3 blank, 3 of sync, 16 more blank, a border of about 19, the
///   display's 200 and one of about 22. A monochrome line is 224 clocks, of which 160 display, 12 follow, 24 are the
///   sync and 28 more come before the display, and a frame is 501 lines: 1 of sync, 34, the display's 400 and 66.
///  </para>
///  <para>
///   No document of Atari's gives the 50 Hz timing, or where in a line the GLUE looks at the sync mode and the
///   resolution. The ST's programmers measured them, and those are common knowledge among them: a 50 Hz line is 512
///   clocks and its frame 313 lines, of which the display is from line 63, and it is from line 34 at 60 Hz and in
///   monochrome. The line numbering, with line 0 first after the sync, is Retrocore's reading of the charts. In a line,
///   counted here from its interrupt, the display starts at clock 52 if the mode is 60 Hz then, at 56 if it is 50 Hz,
///   or at 4 if it is monochrome, and ends at 372 for 60 Hz, 376 for 50 Hz and 164 for monochrome. A change near those
///   comparisons can open a border: on a PAL ST, 26 bytes more on the left and 44 on the right, whose display runs
///   to clock 464 in this model; or 29 lines more at the top and 47 at the bottom, to the vertical sync.
///  </para>
///  <para>
///   The ST, Mega ST and STacy model WS4 (DL4) from Troed's
///   <see href="https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#Horizontal_GLUE_state_machine.2C_ST">
///   GLUE comparison table</see>. The frequency and resolution write order matches the published WS4 pulse
///   and <see href="https://github.com/troed/WSDETECT/releases/tag/v1.0">WSDETECT</see> byte counts, if his write
///   positions are four clocks after our bus-cycle starts. That is a consistent timing model, not a hardware
///   trace of the register latches. The STE and Mega STE have separate GST MCU timing.
///  </para>
///  <para>
///   Troed of SYNC, <see href="https://atari-wiki.co.uk/index.php?title=ST_STE_Scanlines">ST STE Scanlines</see>,
///   gives the ST's PAL compare at 56 and MMU LOAD at 64, not a CPU counter-read measurement. Retrocore keeps the
///   fetch slots at the display edges. Cuddly Demos, More Or Less Zero and Spectrum 512 viewers support modeling
///   that separation as a CPU-visible counter delay on these boards. The Spectrum 512 palette columns also constrain
///   the later pixel output (see <see cref="StShifter"/>).
///  </para>
///  <para>
///   Troed places the color vertical frequency comparisons at clock 502 in
///   <see href="https://atari-wiki.co.uk/index.php?title=ST_STE_Scanlines#Vertical_state_machine">ST STE Scanlines</see>.
///   These decide the next line's display gate. Slot 504 applies the decision unless a potentially late write
///   requires making it first. Cuddly Demos' PAL probe restores 50 Hz at 504 and relies on the earlier sample.
///   Sampling in the last slot of a 224-clock line is a Retrocore assumption, not a measured monochrome comparison.
///  </para>
///  <para>
///   HBL is requested at line start, and color VBL later on line zero, at the inferred sync edge. Each stays until
///   the 68000 acknowledges it. See docs/AtariSTTiming.md for which parts of those phases are measured.
///  </para>
///  <para>
///   The STE's GST MCU, also in the Mega STE, starts high-resolution preload at clock 0, not with the ST's
///   clock-4 display comparison. Troed's
///   <see href="https://atari-wiki.co.uk/index.php?title=ST_STE_Scanlines">ST STE Scanlines</see> describes the
///   measured high-to-low switch at the first word: start display at 16 instead of 56, for 20 additional bytes
///   in PAL. This models that low-resolution case without fine scrolling, as used in More Or Less Zero, not all
///   interrupted preload sequences. Atari's <em>STE Field Service Manual</em> (§2.5) and <em>MegaSTE Service
///   Manual</em> (“GSTMCU”) identify the combined chip; the STacy and Mega ST schematics show separate GLUE and MMU.
///   Troed's GST MCU table places the color start comparisons at 36 and 40, sixteen clocks before the modeled
///   start slots. The comparisons choose those slots without moving fetches on an ordinary line.
///  </para>
///  <para>
///   The STE's fine scrolling has the display enabled for one more fetch of each plane's word (see <see
///  cref="StShifter"/>). It is taken here to come before the others, so that the pixels start where they do without.
///  </para>
///  <para>
///   Reference: [1] <em>Monitor Summary Specifications</em> (Atari, 14 May 1986), the SC1224's and the SM124's timing
///   charts; <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January 1986),
///   sections 5.2, 9 and 10, for the registers and the interrupts.
///  </para>
/// </remarks>
public sealed class StGlue
{
    /// <summary>
    ///  The clocks in one of memory's slots, in which the video has half and the 68000 half.
    /// </summary>
    public const int SlotClocks = 4;

    /// <summary>
    ///  The resolution's code for monochrome, in <c>$FF8260</c>.
    /// </summary>
    internal const int MonochromeMode = 2;

    // The sync mode's bit for 50 Hz, in $FF820A.
    private const int FiftyHertz = 2;

    // Where in a line the GLUE decides its length.
    private const int LengthDecision = 56;

    // See docs/AtariSTTiming.md. Troed suggests a frame-start decision but calls it untested. Our PAL/NTSC transition
    // probe on Hatari 2.6.1 (WS2 to WS4; WS1 is 4 clocks earlier) selects the new standard after writes through clock 72 but before clock 76.
    // This is a compatibility timing in our slot order, not a hardware measurement.
    private const int ClassicFrameLengthSlot = 76;
    // See docs/AtariSTTiming.md. On the ST, round clock 54 (inferred from Dio's HSYNC-to-VSYNC interval) up to slot 56.
    // On the STE, ST-4081 Rev A sheets 26–28 put the edge at 59.5, first visible to the board at slot 60.
    private const int ClassicColorVblSlot = 56;
    private const int EnhancedColorVblSlot = 60;
    private int _vblSlot;

    private const int VerticalDecision = 504;
    private const int MonochromeVerticalDecision = 220;
    private const int HighDisplayStart = 4;
    private const int EnhancedLeftStart = 16;

    // The lines of vertical sync a color frame ends with, and those of a monochrome one.
    private const int SyncLines = 3;
    private const int MonochromeSyncLines = 1;

    private bool _isDisplayLine;
    private bool _endsFrame;
    private bool _enhancedLeftPreload;
    private bool _middleDecided;

    // The color start chosen by the GST MCU, or zero if neither comparison qualified.
    private int _colorStart;

    /// <summary>
    ///  Gets whether the board uses the STE's combined GLUE and MMU, the GST MCU.
    /// </summary>
    internal bool IsEnhanced { get; init; }

    /// <summary>
    ///  Gets the sync mode, <c>$FF820A</c>: bit 0 for external sync, which nothing gives here, and bit 1 for 50 Hz.
    /// </summary>
    public byte SyncMode { get; internal set; }

    /// <summary>
    ///  Gets the resolution, <c>$FF8260</c>, which the GLUE sees the Shifter written: 0 low, 1 medium, 2 monochrome.
    /// </summary>
    public byte Resolution { get; internal set; }

    /// <summary>
    ///  Gets the clock the current line started at.
    /// </summary>
    public ulong LineStart { get; private set; }

    /// <summary>
    ///  Gets the line of the frame, 0 the first after the vertical sync.
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets the clock in the line that the next slot starts at.
    /// </summary>
    public int Position { get; private set; }

    /// <summary>
    ///  Gets the clock the next slot starts at.
    /// </summary>
    internal ulong NextSlot => LineStart + (ulong)Position;

    /// <summary>
    ///  Gets the clocks the current line has, as decided so far.
    /// </summary>
    public int LineClocks { get; private set; } = 508;

    /// <summary>
    ///  Gets the frames begun since power-up, the first not counted.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <summary>
    ///  Gets whether the display is enabled (DE): the video reads memory.
    /// </summary>
    public bool DisplayEnabled { get; private set; }

    /// <summary>
    ///  Gets or sets whether each line reads a word more of each plane, for the STE's fine scrolling.
    /// </summary>
    internal bool FetchesAhead { get; set; }

    /// <summary>
    ///  Gets or sets whether the Shifter displaces pixels, separately from the request for an early fetch.
    /// </summary>
    internal bool ShiftsPixels { get; set; }

    /// <summary>
    ///  Gets the slots the current line's display was enabled early by.
    /// </summary>
    internal int LeadSlots { get; private set; }

    /// <summary>
    ///  Gets whether the beam is past the place in a line where the display ends.
    /// </summary>
    internal bool IsPastDisplay => !DisplayEnabled && Position >= DisplayEnd;

    /// <summary>
    ///  Gets the color frame standard sampled in line zero, which sets its line count, sync and picture origin.
    /// </summary>
    internal bool FrameIs50Hertz { get; private set; }

    /// <summary>
    ///  Gets whether the horizontal blanking interrupt, level 2, waits for an acknowledge.
    /// </summary>
    public bool HorizontalInterrupt { get; private set; }

    /// <summary>
    ///  Gets whether the vertical blanking interrupt, level 4, waits for an acknowledge.
    /// </summary>
    public bool VerticalInterrupt { get; private set; }

    /// <summary>
    ///  Gets the clock at which the outstanding vertical request was raised.
    /// </summary>
    internal ulong VerticalInterruptClock { get; private set; }

    /// <summary>
    ///  Gets the nominal frame clocks for monochrome or the last sampled color frame standard.
    ///  A mid-frame frequency change can still change individual line lengths.
    /// </summary>
    public int FrameClocks => IsMonochrome ? 224 * 501 : FrameIs50Hertz ? 512 * 313 : 508 * 263;

    private bool IsMonochrome => Resolution == MonochromeMode;

    // The late display cutoff follows the horizontal sync position, four clocks earlier on a 508-clock line.
    private int OpenedDisplayEnd => LineClocks == 508 ? 460 : 464;

    private bool Is50Hertz => (SyncMode & FiftyHertz) != 0;

    private int LengthNow => IsMonochrome ? 224 : Is50Hertz ? 512 : 508;

    private int FrameLines => IsMonochrome ? 501 : FrameIs50Hertz ? 313 : 263;

    private int FirstLine => IsMonochrome ? 34 : Is50Hertz ? 63 : 34;

    private int DisplayLines => IsMonochrome ? 400 : 200;

    private int DisplayStart => IsMonochrome
        ? HighDisplayStart
        : IsEnhanced && Position > 40 ? _colorStart : Is50Hertz ? 56 : 52;

    private int DisplayEnd => IsMonochrome ? 164 : Is50Hertz ? 376 : 372;

    // The slots that read a word of each of the resolution's planes.
    private int PlaneSlots => IsMonochrome ? 1 : Resolution == 1 ? 2 : 4;

    private int EarlySlots => FetchesAhead && (ShiftsPixels || Resolution == 0) ? PlaneSlots : 0;

    /// <summary>
    ///  Clears the sync mode, as the reset line does. The counters run on.
    /// </summary>
    internal void Reset()
    {
        SyncMode = 0;
        Resolution = 0;
        HorizontalInterrupt = false;
        VerticalInterrupt = false;
    }

    /// <summary>
    ///  Gets the number of slots before a display edge, a timing decision or the end of the line.
    /// </summary>
    internal int QuietSlots
    {
        get
        {
            if (Position == 0) { return 0; }
            int next;
            if (Position <= LengthDecision)
            {
                int start = DisplayStart;
                int early = start - (EarlySlots * SlotClocks);
                next = Position <= early ? early : Position <= start ? start : LengthDecision;
                if (_enhancedLeftPreload && Position <= EnhancedLeftStart)
                {
                    next = Math.Min(next, Position <= HighDisplayStart ? HighDisplayStart : EnhancedLeftStart);
                }

                if (Position <= 40 && IsEnhanced) { next = Math.Min(next, Position <= 36 ? 36 : 40); }
            }
            else
            {
                next = LineClocks - SlotClocks;
                if (Position <= DisplayEnd) { next = Math.Min(next, DisplayEnd); }

                if (Position <= OpenedDisplayEnd) { next = Math.Min(next, OpenedDisplayEnd); }
                if (Position <= VerticalDecision) { next = Math.Min(next, VerticalDecision); }
            }

            if (Line == 0 && Position <= LastFrameStartSlot) { next = Math.Min(next, NextFrameStartSlot); }
            return Math.Max(0, next - Position) / SlotClocks;
        }
    }

    /// <summary>
    ///  Passes some of the slots <see cref="QuietSlots"/> counts.
    /// </summary>
    /// <param name="count">The slots.</param>
    internal void SkipSlots(int count) => Position += count * SlotClocks;

    /// <summary>
    ///  Gets the next possible blanking interrupt, or an earlier display edge if another chip needs it.
    /// </summary>
    /// <param name="edges">Whether the display edges can change another chip.</param>
    /// <returns>The board clock of the next event.</returns>
    internal ulong NextInterrupt(bool edges)
    {
        if (Position == 0 || _middleDecided) { return NextSlot; }
        if (edges) { return NextSlot + (ulong)(QuietSlots * SlotClocks); }
        if (Line == 0 && Position <= LastFrameStartSlot) { return LineStart + (ulong)NextFrameStartSlot; }
        if (Line == 1 && Position <= LengthDecision && IsEnhanced) { return LineStart + LengthDecision; }

        bool decided = Position > LengthDecision;
        int length = LengthNow;
        ulong nextLine = LineStart + (ulong)(decided ? Math.Max(Position, LineClocks) : length);
        // The STE can change the number of lines before the next interrupt on line one.
        if (!HorizontalInterrupt || (decided && _endsFrame) || (Line == 0 && IsEnhanced)) { return nextLine; }

        int lastLine = Math.Max(FrameLines - 1, decided ? Line + 1 : Line);
        return nextLine + (ulong)((lastLine - Line) * length);
    }

    private int LastFrameStartSlot => IsEnhanced ? _vblSlot : ClassicFrameLengthSlot;

    private int NextFrameStartSlot => Position <= _vblSlot ? _vblSlot : LastFrameStartSlot;

    /// <summary>
    ///  Runs the slot at <see cref="Position"/>: what the GLUE decides as it starts.
    /// </summary>
    /// <returns>Whether a frame started.</returns>
    internal bool StartSlot()
    {
        bool startsFrame = false;
        switch (Position)
        {
            case 0:
                _enhancedLeftPreload = IsEnhanced && IsMonochrome;
                // In a color line, the clock-zero preload can already fetch the group the STE was asked to read ahead.
                // Fullast Vinner 2 leaves the request set but clears displacement, so that group is shown, not skipped.
                if (_enhancedLeftPreload && LineClocks != 224 && FetchesAhead && !ShiftsPixels)
                {
                    EnableDisplay(leadSlots: 0);
                }

                _colorStart = 0;
                HorizontalInterrupt = true; // HBL stays at slot zero; see docs/AtariSTTiming.md.
                startsFrame = Line == 0;
                if (startsFrame)
                {
                    _vblSlot = IsMonochrome ? 0 : IsEnhanced ? EnhancedColorVblSlot : ClassicColorVblSlot;
                    if (_vblSlot == 0) { RequestVbl(); }
                }

                break;
            case ClassicFrameLengthSlot when Line == 0 && !IsEnhanced:
                FrameIs50Hertz = Is50Hertz;
                break;
            case HighDisplayStart when IsEnhanced:
                if (IsMonochrome)
                {
                    if (_enhancedLeftPreload) { EnableDisplay(leadSlots: 0); }
                    _enhancedLeftPreload = false;
                    return false;
                }

                _enhancedLeftPreload &= Resolution == 0 && !FetchesAhead;
                break;
            case EnhancedLeftStart when _enhancedLeftPreload && Resolution == 0:
                EnableDisplay(leadSlots: 0);
                break;
            case 36 when IsEnhanced && !IsMonochrome && !Is50Hertz:
                _colorStart = 52;
                break;
            case 40 when IsEnhanced && !IsMonochrome && Is50Hertz && _colorStart == 0:
                _colorStart = 56;
                break;
            case VerticalDecision:
            case MonochromeVerticalDecision when LineClocks == 224:
            case LengthDecision:
                if (!_middleDecided) { DecideMiddle(); }
                _middleDecided = false;
                break;
            case 164 when IsMonochrome:
            case 372 when !IsMonochrome && !Is50Hertz:
            case 376 when !IsMonochrome && Is50Hertz:
            case 460 when LineClocks == 508:
            case 464:
                DisplayEnabled = false;
                break;
        }

        if (Line == 0 && Position != 0 && Position == _vblSlot) { RequestVbl(); }

        if (Position == DisplayStart) { EnableDisplay(leadSlots: 0); }
        else if (Position == DisplayStart - (EarlySlots * SlotClocks))
        {
            EnableDisplay(ShiftsPixels ? PlaneSlots : 0);
        }

        return startsFrame;
    }

    private void RequestVbl()
    {
        if (VerticalInterrupt) { return; }
        VerticalInterrupt = true;
        VerticalInterruptClock = NextSlot;
    }

    private void DecideMiddle()
    {
        if (Position == LengthDecision)
        {
            LineClocks = LengthNow;
            // ST-4081 Rev A sheets 26–27: the frame standard is loaded with line one's length, in the slot
            // containing clock 59.5. The last write that counts starts at 52; a write starting at 56 is too late.
            if (Line == 1 && IsEnhanced) { FrameIs50Hertz = Is50Hertz; }
            _endsFrame = Line + 1 >= FrameLines;
        }
        else
        {
            DecideDisplayLine(_endsFrame ? 0 : Line + 1);
        }
    }

    /// <summary>
    ///  Applies a comparison that would otherwise run next if this mode write starts too late to count.
    /// </summary>
    /// <param name="isLate">Whether the write starts between slots.</param>
    internal void BeforeWrite(bool isLate)
    {
        // A color line passes slot 220 without a comparison, so it must not mark the decision as done there.
        bool isVertical = Position == VerticalDecision || (Position == MonochromeVerticalDecision && LineClocks == 224);
        if (IsEnhanced ? isVertical : isLate && (isVertical || Position == LengthDecision))
        {
            if (!_middleDecided) { DecideMiddle(); }
            _middleDecided = true;
        }
    }

    /// <summary>
    ///  Ends the slot, and with it the line and the frame if it is their last.
    /// </summary>
    internal void EndSlot()
    {
        Position += SlotClocks;
        if (Position <= LengthDecision || Position < LineClocks) { return; }
        LineStart += (ulong)Position;
        Position = 0;
        DisplayEnabled = false;
        Line++;
        if (_endsFrame)
        {
            Line = 0;
            Frames++;
        }
    }

    /// <summary>
    ///  Acknowledges an interrupt: it no longer waits.
    /// </summary>
    /// <param name="level">Its level, 2 or 4.</param>
    internal void Acknowledge(int level)
    {
        if (level == 4) { VerticalInterrupt = false; }
        else { HorizontalInterrupt = false; }
    }

    private void EnableDisplay(int leadSlots)
    {
        if (!DisplayEnabled) { LeadSlots = leadSlots; }
        DisplayEnabled = _isDisplayLine;
    }

    // Whether the next line displays. The line and frame lengths have already been decided.
    private void DecideDisplayLine(int line)
    {
        int syncLines = IsMonochrome ? MonochromeSyncLines : SyncLines;
        if (line == FirstLine) { _isDisplayLine = true; }
        else if (line == FirstLine + DisplayLines || line == FrameLines - syncLines || line == 0)
        {
            _isDisplayLine = false;
        }
    }
}
