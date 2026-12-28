// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <content>The attributes, and the picture on the 5151.</content>
public sealed partial class Mda
{
    private const int FontSize = 0x1000;

    // The upper lines of the characters are 8 in the character generator's first 2K, and the others in its second.
    private const int LowerLines = 0x800;

    // The scan line of a character that U47 underlines.
    private const int UnderlineRow = 12;

    // What an attribute's codes for the foreground and the background decode to (U48 and U49, sheet 5).
    private const int ColorMask = 0x77;
    private const int Reverse = 0x70;
    private const int ForegroundMask = 0x07;
    private const int UnderlineForeground = 0x01;

    // The connector's video line and its intensity, as EgaFrame has them.
    private const byte Video = 0x08;
    private const byte Intensity = 0x10;

    // The BIOS's picture starts 16 characters of 9 dots after the horizontal sync does, one more than the EGA's.
    private readonly EgaFrame _scanned = new(EgaMonitor.Monochrome, left: CharacterDots);
    private readonly EgaFrame _whole = new(EgaMonitor.Monochrome, left: CharacterDots);
    private EgaBeam _beam;

    // The video line's level in the character on the screen, the first dot in bit 8.
    private int _output;

    /// <inheritdoc/>
    public int Width => _scanned.Width;

    /// <inheritdoc/>
    public int Height => _scanned.Height;

    /// <summary>
    ///  Gets the processor's clocks in a frame: the 370 lines of 98 characters that the manual's values for the 6845
    ///  make.
    /// </summary>
    public int CyclesPerFrame => (int)(98L * CharacterDots * 370 * ClockRate / DotRate);

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        CatchUp();
        if (!scanned) { DrawWhole(); }
        ReadOnlySpan<byte> from = (scanned ? _scanned : _whole).Pixels;
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int index = 0; index < from.Length; index++) { output[index] = Ega.MonochromeColors[from[index]]; }
    }

    /// <summary>
    ///  Renders the scanned frame.
    /// </summary>
    /// <returns>The frame in RGBA.</returns>
    public byte[] RenderBitmap()
    {
        byte[] pixels = new byte[Width * Height * 4];
        Render(pixels, scanned: true);
        return pixels;
    }

    // Draws from a copy of the 6845 until a whole frame has gone by; an odd one gives up after three, and with the clock
    // off there is none.
    private void DrawWhole()
    {
        const int maximumCharacters = 3 * 98 * 370;
        Array.Clear(_whole.Pixels);
        if ((Mode & HighResolution) == 0) { return; }
        Crtc6845 crtc = _crtc.Clone();
        EgaBeam beam = new() { VerticalSync = crtc.VerticalSync };
        for (int character = 0, frames = 0; character < maximumCharacters && frames < 2; character++)
        {
            bool wasSync = beam.VerticalSync;
            crtc.Tick();
            Draw(ref beam, _whole, crtc);
            if (beam.VerticalSync && !wasSync) { frames++; }
        }
    }

    // Draws the 6845's character and gives its dots on the video line.
    private int Draw(ref EgaBeam beam, EgaFrame frame, Crtc6845 crtc)
    {
        beam.Advance(CharacterDots, crtc.HorizontalSync, crtc.VerticalSync, frame, isTall: false);
        Span<byte> dots = stackalloc byte[CharacterDots];
        int video = 0;
        if (crtc.DisplayEnable) { video = DrawCharacter(dots, crtc.Address, crtc.RowAddress, crtc.Cursor); }
        else { dots.Clear(); }

        frame.Draw(in beam, dots);
        return video;
    }

    private int DrawCharacter(Span<byte> dots, int cell, int row, bool cursor)
    {
        // With the video off the attribute's latch is held clear (U31), which shows nothing but the cursor.
        int address = (cell << 1) & (MemorySize - 1);
        int character = _memory[address];
        int attribute = (Mode & VideoEnable) != 0 ? _memory[address + 1] : 0;
        bool blinks = (Mode & BlinkEnable) != 0;

        // The cursor is on for 8 frames in 16, and a blinking character for 16 in 32.
        int shape = 0;
        bool isHidden = (attribute & ColorMask) == 0
            || (blinks && (attribute & 0x80) != 0 && (_crtc.Fields & 0x10) != 0 && !cursor);

        if (!isHidden) { shape = Shape(character, attribute, row); }
        if (cursor && (_crtc.Fields & 8) != 0) { shape = 0x1FF; }

        // The video line is turned over in reverse video, but the intensity follows the character's dots.
        bool reversed = (attribute & ColorMask) == Reverse;
        int on = (attribute & 0x08) != 0 ? Intensity : 0;
        int off = !blinks && (attribute & 0x80) != 0 ? Intensity : 0;
        byte set = (byte)((reversed ? 0 : Video) | on);
        byte clear = (byte)((reversed ? Video : 0) | off);
        CgaFrame.DrawTextDots(dots[..8], shape >> 1, set, clear);
        dots[8] = (shape & 1) != 0 ? set : clear;
        return reversed ? shape ^ 0x1FF : shape;
    }

    // The nine dots of a character's line. The ninth is off, but for the codes C0h to DFh, which repeat the eighth so
    // that their lines and blocks meet (sheet 7).
    private int Shape(int character, int attribute, int row)
    {
        if (row == UnderlineRow && (attribute & ForegroundMask) == UnderlineForeground) { return 0x1FF; }
        int dots = _font[(character << 3) | (row & 7) | ((row & 8) != 0 ? LowerLines : 0)];
        return (dots << 1) | ((character & 0xE0) == 0xC0 ? dots & 1 : 0);
    }
}
