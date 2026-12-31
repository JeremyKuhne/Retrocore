// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's picture and interrupt: the HD6845S addresses the RAM and times the syncs, and the gate array turns two
///  bytes a microsecond into dots through its palette, and counts lines for the interrupt.
/// </summary>
/// <remarks>
///  <para>
///   All from the <i>CPC 464/664/6128 Firmware</i> manual (SOFT 968), Appendix XII, and the circuit diagram in the
///   <i>CPC464 Service Manual</i>. The gate array has one write-only port, where bits 6 and 7 of the byte say what it
///   is: 0 chooses a pen, bits 0 to 3, or with bit 4 set the border; 1 gives it a colour of 32, five of which are
///   others again; 2 is the mode, bits 0 and 1, which changes in the next horizontal sync, with the ROMs to leave out
///   in bits 2 and 3, and bit 4 to put off the interrupt.
///  </para>
///  <para>
///   The interrupt comes from a counter of horizontal syncs, at every 52nd, and the Z80's acknowledge clears the
///   counter's top bit, so the next is no sooner than 20 lines on. The vertical sync starts the counter again, two
///   lines into it, interrupting then if the last was 32 lines ago or more, which keeps it in step with the picture.
///   The manual says that much but for the 32, and that a mode byte with bit 4 clears the counter's top bit. MAME's
///   machine was measured to need the 32 and to clear all of the counter, which this one does too.
///  </para>
///  <para>
///   The RAM's address is the 6845's: MA0 to MA9 are A1 to A10, the row's line A11 to A13, and MA12 and MA13 A14 and
///   A15, so MA10 and MA11 are lost and each of the four 16K blocks wraps round. A 6128's second 64K is never shown.
///  </para>
///  <para>
///   The frame is what a monitor shows of the firmware's: 48 of a line's 64 microseconds, from 15 after the horizontal
///   sync starts, at 16 dots each, and 272 lines from the 36th after the vertical sync starts, each two pixels high.
///   The firmware's picture is 40 microseconds by 200 lines in the middle.
///  </para>
///  <para>
///   Where things change within a line is from Longshot's <i>Amstrad CPC CRTC Compendium</i> (CC BY-NC-ND), 9 and 27.6. The
///   gate array sends out the dots of two bytes as it reads the next two, so a sync comes a microsecond before the
///   character it is in. A colour shows from the middle of the character going out, and mode 2's dots are one to the left
///   of the other modes'. <see cref="CpcBeam"/> has the syncs and when a mode is taken. That is in the middle of a byte, whose
///   last dots can then be of pens that neither mode has there. What takes the place of the bits that are gone depends on
///   the gate array: this is a 40010, which has zeros, as the one in the photographs of SHAKER's screens AR does.
///  </para>
/// </remarks>
public sealed partial class CpcVideo : IVideoSource
{
    /// <summary>
    ///  The width of the frame in pixels.
    /// </summary>
    internal const int FrameWidth = 768;

    /// <summary>
    ///  The height of the frame in pixels, two to a line.
    /// </summary>
    internal const int FrameHeight = 544;

    /// <summary>
    ///  The Z80's T-states in a frame as the firmware sets the 6845: 312 lines of 64 microseconds.
    /// </summary>
    internal const int FrameCycles = 312 * 64 * 4;

    /// <summary>
    ///  The number of the border's pen.
    /// </summary>
    public const int BorderPen = 16;

    private const int Lines = FrameHeight / 2;
    private const int CharacterDots = CpcMonitor.CharacterDots;
    private const int FirstDot = 15 * CharacterDots;
    private const int FirstLine = 36;
    private const int FramePeriods = FrameCycles / 4;

    private const int InterruptLines = 52;
    private const int CounterTopBit = 0x20;
    private const int SyncLines = 2;

    // The mode whose dots go out one before the others'.
    private const int EarlyMode = 2;

    // The mode byte's bits.
    private const byte ModeBits = 0x03;
    private const byte LowerRomOff = 0x04;
    private const byte UpperRomOff = 0x08;
    private const byte ClearsCounter = 0x10;

    // Black, as the reset leaves the border, by the gate array's numbers.
    private const byte BlackColour = 20;

    private static readonly uint[] s_palette = CreatePalette();

    // How far a byte has been shifted in each mode when another one takes over.
    private static readonly int[] s_changeShifts = [1, 2, 5, 1];
    private static readonly ulong[][] s_pens = [.. Enumerable.Range(0, 4).Select(CreatePens)];

    private readonly Hd6845S _crtc = new();
    private readonly byte[] _ram;
    private readonly uint[] _frame = new uint[FrameWidth * Lines];

    // The 16 pens' colours, then the border's, as the gate array numbers them, and as the frame has them.
    private readonly byte[] _colours = new byte[BorderPen + 1];
    private readonly uint[] _dots = new uint[BorderPen + 1];
    private int _pen;
    private int _nextMode;
    private int _lines;
    private int _syncLines;
    private int _mode;
    private bool _interruptRequest;
    private CpcBeam _beam = new();

    /// <summary>
    ///  Creates the video.
    /// </summary>
    /// <param name="ram">The RAM, whose first 64K is shown.</param>
    internal CpcVideo(byte[] ram)
    {
        _ram = ram;
        _frame.AsSpan().Fill(s_palette[BlackColour]);
        for (int pen = 0; pen <= BorderPen; pen++) { SetColour(pen, BlackColour); }
    }

    /// <summary>
    ///  Gets the 6845 as it is now. Get it again after the machine has run, rather than keep it.
    /// </summary>
    public Hd6845S Crtc
    {
        get
        {
            CatchUp();

            // Its registers may be about to change.
            _due = 1;
            return _crtc;
        }
    }

    /// <summary>
    ///  Gets whether the 6845's vertical sync is on.
    /// </summary>
    internal bool VerticalSync
    {
        get
        {
            CatchUp();
            return _crtc.VerticalSync;
        }
    }

    /// <summary>
    ///  Gets the mode being shown: 0 for 16 colours, 1 for 4, 2 for 2, and 3, which the manual says not to use, for 4
    ///  colours at mode 0's width.
    /// </summary>
    public int Mode
    {
        get
        {
            CatchUp();
            return _mode;
        }
    }

    /// <summary>
    ///  Gets whether the firmware's ROM is in the Z80's space, over the first 16K of RAM.
    /// </summary>
    public bool IsLowerRomOn { get; private set; } = true;

    /// <summary>
    ///  Gets whether BASIC's or another upper ROM is in the Z80's space, over the last 16K of RAM.
    /// </summary>
    public bool IsUpperRomOn { get; private set; } = true;

    /// <summary>
    ///  Gets whether the gate array asks for an interrupt, which it does until the Z80 acknowledges it.
    /// </summary>
    public bool InterruptRequest => _interruptRequest;

    /// <summary>
    ///  Gets the lines counted towards the next interrupt, 0 to 51.
    /// </summary>
    public int InterruptCounter
    {
        get
        {
            CatchUp();
            return _lines;
        }
    }

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => FrameCycles;

    /// <summary>
    ///  Gets a pen's colour as the gate array numbers it, 0 to 31.
    /// </summary>
    /// <param name="pen">The pen, 0 to 15, or <see cref="BorderPen"/>.</param>
    /// <returns>The colour.</returns>
    public int Colour(int pen) => _colours[pen];

    /// <summary>
    ///  Gets the RAM's address for the first of the two bytes of a character.
    /// </summary>
    /// <param name="address">The 6845's 14-bit address.</param>
    /// <param name="line">The line of the row.</param>
    /// <returns>The address, which is even.</returns>
    public static int ScreenAddress(int address, int line) =>
        ((address & 0x3000) << 2) | ((line & 7) << 11) | ((address & 0x3FF) << 1);

    /// <summary>
    ///  Gets the pen of one of a byte's eight dots.
    /// </summary>
    /// <param name="mode">The mode, 0 to 3.</param>
    /// <param name="value">The byte.</param>
    /// <param name="dot">The dot, 0 for the leftmost, half a mode 1's pixel or a quarter of a mode 0's.</param>
    /// <returns>The pen.</returns>
    public static int Pen(int mode, byte value, int dot) => (int)(s_pens[mode][value] >> (dot * 8)) & 0x0F;

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, FrameWidth, FrameHeight);
        CatchUp();
        uint[] frame = scanned ? _frame : DrawFrame();
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int line = 0; line < Lines; line++)
        {
            ReadOnlySpan<uint> dots = frame.AsSpan(line * FrameWidth, FrameWidth);
            dots.CopyTo(output[(line * 2 * FrameWidth)..]);
            dots.CopyTo(output[(((line * 2) + 1) * FrameWidth)..]);
        }
    }

    // Draws a whole frame of what is in the RAM now, from a copy of the 6845: from where it is to the start of a frame,
    // and then the frame.
    private uint[] DrawFrame()
    {
        uint[] frame = new uint[FrameWidth * Lines];
        frame.AsSpan().Fill(s_palette[BlackColour]);
        Hd6845S crtc = _crtc.Clone();

        // The beam as it is, so that a sync that has started already isn't taken for the next.
        CpcBeam beam = _beam;
        int frames = 0;
        for (int period = 0; period < FramePeriods * 3 && frames < 2; period++)
        {
            crtc.Tick();
            CpcBeamEvents events = beam.Move(crtc);
            if ((events & CpcBeamEvents.Frame) != 0) { frames++; }
            if (frames == 1) { Draw(ref beam, frame, crtc, _mode); }
        }

        return frame;
    }

    /// <summary>
    ///  Writes the gate array's port.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Write(byte value)
    {
        CatchUp();
        switch (value >> 6)
        {
            case 0:
                _pen = (value & BorderPen) != 0 ? BorderPen : value & 0x0F;
                break;
            case 1:
                SetColour(_pen, (byte)(value & 0x1F));
                RedrawFrom(CpcBeam.ColourDot);
                break;
            case 2:
                _nextMode = value & ModeBits;
                if (_beam.TakesMode) { _mode = _nextMode; }
                IsLowerRomOn = (value & LowerRomOff) == 0;
                IsUpperRomOn = (value & UpperRomOff) == 0;
                if ((value & ClearsCounter) != 0)
                {
                    _lines = 0;
                    _interruptRequest = false;
                    FindNextInterrupt();
                }

                break;
        }
    }

    /// <summary>
    ///  Takes the Z80's acknowledge of the interrupt.
    /// </summary>
    internal void Acknowledge()
    {
        CatchUp();
        _interruptRequest = false;
        _lines &= ~CounterTopBit;
        FindNextInterrupt();
    }

    /// <summary>
    ///  Resets the gate array and the 6845. The palette, which the manual says is then undefined, stays, but the border
    ///  is black.
    /// </summary>
    internal void Reset()
    {
        CatchUp();
        _crtc.Reset();
        SetColour(BorderPen, BlackColour);
        _pen = 0;
        _mode = _nextMode = 0;
        IsLowerRomOn = IsUpperRomOn = true;
        _interruptRequest = false;
        _lines = _syncLines = 0;
        FindNextInterrupt();
    }

    /// <summary>
    ///  Writes a register of the 6845.
    /// </summary>
    /// <param name="register">The register's address: 0 to choose one, or 1 for the one chosen.</param>
    /// <param name="value">The byte.</param>
    /// <param name="dot">
    ///  The dot of the character being sent out from which a sync that it starts or ends shows.
    /// </param>
    internal void WriteCrtc(int register, byte value, int dot)
    {
        CatchUp();
        bool wasSync = _crtc.HorizontalSync;
        bool wasDisplayed = _crtc.DisplayEnable;
        bool endedHalfway = _crtc.EndsDisplayHalfway;
        _crtc.Write(register, value);

        // What the write makes border of the character, all of it or its second half, or no longer does, shows from its
        // start. The photographs of SHAKER's screens show it: A2 A, C and D for a skew, in every microsecond around a
        // line's end, A7 for R0 and B7 for R6.
        if (wasDisplayed != _crtc.DisplayEnable || endedHalfway != _crtc.EndsDisplayHalfway)
        {
            _beam.Next = new(_crtc);
        }

        if (_crtc.HorizontalSync != wasSync)
        {
            bool wasBlack = _beam.IsBlack;
            CountEvents(_beam.ChangeSync(_crtc.HorizontalSync));
            if (_beam.IsBlack != wasBlack) { RedrawFrom(dot); }
        }

        FindNextInterrupt();
    }

    // Draws the character being sent out again from a dot on, which has turned black, or no longer is.
    private void RedrawFrom(int dot)
    {
        int left = _beam.Dot - FirstDot;
        int line = _beam.Line - FirstLine;
        if ((uint)line >= Lines) { return; }
        Span<uint> dots = stackalloc uint[CharacterDots];
        if (_beam.IsBlack)
        {
            dots.Fill(s_palette[BlackColour]);
        }
        else
        {
            DrawShown(dots, _beam);
        }

        CopyDots(dots[dot..], _frame, line, left + dot);
    }

    // Runs one microsecond, a character of the 6845's.
    private void Step()
    {
        _crtc.Tick();
        CpcBeamEvents events = _beam.Move(_crtc);
        int mode = _mode;
        if ((events & CpcBeamEvents.Mode) != 0) { _mode = _nextMode; }
        CountEvents(events);
        Draw(ref _beam, _frame, _crtc, mode);
    }

    private void CountEvents(CpcBeamEvents events)
    {
        // A horizontal sync that ends as the vertical one starts isn't the first of its two.
        if ((events & CpcBeamEvents.LineEnd) != 0) { CountLine(); }
        if ((events & CpcBeamEvents.VerticalSync) != 0) { _syncLines = SyncLines; }
    }

    private void CountLine()
    {
        if (++_lines == InterruptLines)
        {
            _lines = 0;
            _interruptRequest = true;
        }

        if (_syncLines == 0 || --_syncLines > 0) { return; }
        if ((_lines & CounterTopBit) != 0) { _interruptRequest = true; }
        _lines = 0;
    }

    // Draws a character, which starts in the mode given and ends in the one now.
    private void Draw(ref CpcBeam beam, uint[] frame, Hd6845S crtc, int mode)
    {
        int left = beam.Dot - FirstDot;
        int line = beam.Line - FirstLine;
        beam.Shown = beam.Next;
        beam.Next = new(crtc);
        beam.ShownMode = mode;
        if (mode == EarlyMode && !beam.StartsBlack) { DrawFirstDot(beam.Shown, frame, line, left); }
        if (left <= -CharacterDots || left >= FrameWidth || (uint)line >= Lines) { return; }
        Span<uint> dots = stackalloc uint[CharacterDots];
        DrawShown(dots, beam);
        if (beam.StartsBlack) { dots[..CpcBeam.BlackDot].Fill(s_palette[BlackColour]); }
        if (beam.IsBlack) { dots[CpcBeam.BlackDot..].Fill(s_palette[BlackColour]); }
        CopyDots(dots, frame, line, left);
    }

    // Draws the character that is going out, which may have started in another mode than it ends in.
    private void DrawShown(Span<uint> dots, in CpcBeam beam)
    {
        DrawCharacter(dots, beam.Shown, beam.Next, _mode);
        if (beam.ShownMode == _mode) { return; }
        Span<uint> old = stackalloc uint[CharacterDots];
        DrawCharacter(old, beam.Shown, beam.Next, beam.ShownMode);
        old[..CpcBeam.ModeDot].CopyTo(dots);
        DrawChange(dots[CpcBeam.ModeDot..], beam.Shown, beam.ShownMode);
    }

    // Draws the dots that go out in a character's time. In mode 2 they are a dot ahead of the other modes', so the last
    // is the next character's.
    private void DrawCharacter(Span<uint> dots, CpcCharacter character, CpcCharacter next, int mode)
    {
        DrawCharacter(dots, character, mode);
        if (mode != EarlyMode) { return; }
        dots[1..].CopyTo(dots);
        dots[^1] = FirstDotOf(next);
    }

    // Draws the rest of the byte in which the mode changes. The byte has been shifted in the old mode, once for each pixel
    // that has ended and with zeros behind it, and the new mode takes its pens from where the bits are then.
    private void DrawChange(Span<uint> dots, CpcCharacter character, int mode)
    {
        if (!character.IsDisplayed) { return; }
        ulong pens = s_pens[_mode][(byte)(_ram[character.Address] << s_changeShifts[mode])];

        // In mode 2 the byte ends a dot sooner.
        int count = _mode == EarlyMode ? 3 : 4;
        for (int dot = 0; dot < count; dot++) { dots[dot] = _dots[(int)(pens >> (dot * 8)) & 0x0F]; }
    }

    // Draws mode 2's first dot of a character again, in the last place of the one before. That was drawn before what was
    // written in its microsecond, which can have changed the character. The one after the frame has its first in it.
    private void DrawFirstDot(CpcCharacter character, uint[] frame, int line, int left)
    {
        if (left is <= 0 or > FrameWidth || (uint)line >= Lines) { return; }
        frame[(line * FrameWidth) + left - 1] = FirstDotOf(character);
    }

    private uint FirstDotOf(CpcCharacter character) => character.IsDisplayed
        ? _dots[(int)s_pens[EarlyMode][_ram[character.Address]] & 0x0F]
        : _dots[BorderPen];

    private void DrawCharacter(Span<uint> dots, CpcCharacter character, int mode)
    {
        if (!character.IsDisplayed)
        {
            dots.Fill(_dots[BorderPen]);
            return;
        }

        DrawBytes(dots, character.Address, s_pens[mode]);
        if (character.EndsHalfway) { dots[(CharacterDots / 2)..].Fill(_dots[BorderPen]); }
    }

    // Copies the dots that are inside the frame.
    private static void CopyDots(ReadOnlySpan<uint> dots, uint[] frame, int line, int left)
    {
        int start = Math.Max(-left, 0);
        int end = Math.Min(dots.Length, FrameWidth - left);
        if (start < end) { dots[start..end].CopyTo(frame.AsSpan((line * FrameWidth) + left + start)); }
    }

    private void DrawBytes(Span<uint> dots, int address, ulong[] table)
    {
        ulong first = table[_ram[address]];
        ulong second = table[_ram[address + 1]];
        for (int dot = 0; dot < 8; dot++)
        {
            dots[dot] = _dots[(int)(first >> (dot * 8)) & 0x0F];
            dots[dot + 8] = _dots[(int)(second >> (dot * 8)) & 0x0F];
        }
    }

    private void SetColour(int pen, byte colour)
    {
        _colours[pen] = colour;
        _dots[pen] = s_palette[colour];
    }

    // The pens of a byte's eight dots in a mode, the leftmost in the lowest byte.
    private static ulong[] CreatePens(int mode)
    {
        ulong[] pens = new ulong[256];
        for (int value = 0; value < 256; value++)
        {
            for (int dot = 0; dot < 8; dot++)
            {
                // A pixel is 1, 2 or 4 dots wide. Its pen's bits are at 7, 3, 5 and 1, the lowest first, less the
                // pixel's number in the byte.
                int Bit(int bit) => (value >> (bit - (mode switch { 1 => dot / 2, 2 => dot, _ => dot / 4 }))) & 1;
                int pen = mode switch
                {
                    0 => Bit(7) | (Bit(3) << 1) | (Bit(5) << 2) | (Bit(1) << 3),
                    2 => Bit(7),
                    _ => Bit(7) | (Bit(3) << 1)
                };

                pens[value] |= (ulong)pen << (dot * 8);
            }
        }

        return pens;
    }

    // The firmware's number for each of the gate array's 32 colours (SOFT 968, Appendix V): 9 times green, 3 times red
    // and once blue, each off, half on or on.
    private static uint[] CreatePalette()
    {
        ReadOnlySpan<byte> colours =
        [
            13, 13, 19, 25, 1, 7, 10, 16, 7, 25, 24, 26, 6, 8, 15, 17,
            1, 19, 18, 20, 0, 2, 9, 11, 4, 22, 21, 23, 3, 5, 12, 14
        ];

        ReadOnlySpan<byte> levels = [0x00, 0x80, 0xFF];
        uint[] palette = new uint[colours.Length];
        Span<byte> bytes = MemoryMarshal.AsBytes(palette.AsSpan());
        for (int i = 0; i < colours.Length; i++)
        {
            int colour = colours[i];
            bytes[i * 4] = levels[colour / 3 % 3];
            bytes[(i * 4) + 1] = levels[colour / 9];
            bytes[(i * 4) + 2] = levels[colour % 3];
            bytes[(i * 4) + 3] = 0xFF;
        }

        return palette;
    }
}
