// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <content>The attribute controller, and the picture.</content>
public sealed partial class Ega
{
    // The attribute controller's mode control register. The text has the display type's bit the other way round from
    // the BIOS, which sets it for the monochrome display alone.
    private const int GraphicsAttribute = 0x01;
    private const int MonochromeAttribute = 0x02;
    private const int LineGraphics = 0x04;
    private const int Blink = 0x08;

    // The graphics controllers' mode register's bit for pixels of two bits, and the miscellaneous one's for graphics.
    private const int Interleave = 0x20;
    private const int GraphicsMode = 0x01;

    // The most dots of a character: 9, each two clocks long.
    private const int MaximumDots = 18;

    private static readonly uint[] s_sixteenColors = MakeColors(static color => FromRgbi(color));
    private static readonly uint[] s_sixtyFourColors = MakeColors(static color => FromSixBits(color));

    /// <summary>
    ///  Gets what the 5151 shows for the outputs: bit 3 is its video line, and bit 4 its intensity.
    /// </summary>
    internal static uint[] MonochromeColors { get; } = MakeColors(static color => FromMonochrome(color));

    private readonly byte[] _palette = new byte[16];
    private readonly EgaFrame _scanned;
    private readonly EgaFrame _whole;
    private EgaBeam _beam;
    private int _attributeMode;
    private byte _overscan;
    private int _planeEnable;
    private int _panning;
    private int _lastWidth = 8;
    private byte _output;

    /// <inheritdoc/>
    public int Width => _scanned.Width;

    /// <inheritdoc/>
    public int Height => _scanned.Height;

    /// <summary>
    ///  Gets the lines in the scanned frame: half its rows for a color monitor's modes of 200 lines, and otherwise all.
    /// </summary>
    public int ScanLines => _scanned.IsDoubled ? Height / 2 : Height;

    /// <summary>
    ///  Gets the processor's clocks in a frame: 262 lines of 912 dots, or for the 5151 the 370 of 882 dots of the
    ///  faster clock that its text has. Modes with other lines take up to 1.4% longer.
    /// </summary>
    public int CyclesPerFrame => Monitor == EgaMonitor.Monochrome
        ? (int)(882L * 370 * FastClocks / FastDots)
        : 912 * 262 / PcTiming.DotsPerClock;

    /// <summary>
    ///  Gets whether the attribute controller shows the memory's picture, and not the border's color alone.
    /// </summary>
    public bool IsPictureOn => (_attributeIndex & 0x20) != 0;

    /// <summary>
    ///  Gets the 16 palette registers.
    /// </summary>
    public ReadOnlySpan<byte> Palette => _palette;

    /// <summary>
    ///  Gets the dots of a character: 8 or 9.
    /// </summary>
    public int CharacterPixels => (Memory.Sequencer[1] & NarrowCharacter) != 0 ? 8 : 9;

    private int CharacterDots => (Memory.Sequencer[1] & HalfClock) != 0 ? CharacterPixels * 2 : CharacterPixels;

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        if (!scanned) { DrawWhole(); }
        ReadOnlySpan<byte> from = (scanned ? _scanned : _whole).Pixels;
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        uint[] fewColors = Monitor == EgaMonitor.Monochrome ? MonochromeColors : s_sixteenColors;
        uint[] manyColors = Monitor == EgaMonitor.Enhanced ? s_sixtyFourColors : fewColors;
        for (int index = 0; index < from.Length; index++)
        {
            int color = from[index];
            output[index] = ((color & EgaFrame.SixBits) != 0 ? manyColors : fewColors)[color & 0x3F];
        }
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

    private void WriteAttribute(byte value)
    {
        int index = _attributeIndex & 0x1F;
        switch (index)
        {
            case < 0x10:
                // With the address's bit 5 on, the picture has the palette's address, and not the processor.
                if (!IsPictureOn) { _palette[index] = (byte)(value & 0x3F); }
                break;
            case 0x10:
                _attributeMode = value;
                break;
            case 0x11:
                _overscan = (byte)(value & 0x3F);
                break;
            case 0x12:
                _planeEnable = value;
                break;
            case 0x13:
                _panning = value & 0x0F;
                break;
        }
    }

    // Draws from a copy of the CRT controller until a whole frame has gone by; a stopped or odd one gives up.
    private void DrawWhole()
    {
        const int maximumDots = 3 * 912 * 512;
        Array.Clear(_whole.Pixels);
        if (!IsRunning) { return; }
        EgaCrtc crtc = Crtc.Clone();
        EgaBeam beam = new() { VerticalSync = crtc.VerticalSync };
        int width = CharacterDots;
        for (int dot = 0, frames = 0; dot < maximumDots && frames < 2; dot += width)
        {
            bool wasSync = beam.VerticalSync;
            crtc.Tick();
            Draw(ref beam, _whole, crtc, width);
            if (beam.VerticalSync && !wasSync) { frames++; }
        }
    }

    // Draws the CRT controller's character and gives its first dot.
    private byte Draw(ref EgaBeam beam, EgaFrame frame, EgaCrtc crtc, int width)
    {
        bool isTall = (Miscellaneous & NegativeVertical) != 0;
        beam.Advance(width, crtc, frame, isTall);

        int count = CharacterPixels;
        byte kind = isTall ? EgaFrame.SixBits : (byte)0;
        Span<byte> dots = stackalloc byte[MaximumDots];
        Span<byte> pixels = dots[..count];
        if (crtc.Blank)
        {
            pixels.Fill(kind);
        }
        else if (!crtc.DisplayEnable || !IsPictureOn)
        {
            pixels.Fill((byte)(_overscan | kind));
        }
        else
        {
            DrawCells(pixels, crtc);
            if (isTall)
            {
                foreach (ref byte pixel in pixels) { pixel |= kind; }
            }
        }

        if ((Memory.Sequencer[1] & HalfClock) != 0)
        {
            for (int pixel = count - 1; pixel >= 0; pixel--) { dots[pixel * 2] = dots[(pixel * 2) + 1] = dots[pixel]; }
            count *= 2;
        }

        frame.Draw(in beam, dots[..count]);
        return dots[0];
    }

    // The panning moves the picture to the left, so that the next character's first pixels come in at the right.
    private void DrawCells(Span<byte> pixels, EgaCrtc crtc)
    {
        // With 9 dots 8 is none, and 0 is one.
        int count = pixels.Length;
        int shift = count == 9 ? (_panning >= 8 ? 0 : _panning + 1) : _panning & 7;
        DrawCell(pixels, crtc, crtc.Cell);
        if (shift == 0) { return; }
        Span<byte> next = stackalloc byte[MaximumDots];
        next = next[..count];
        DrawCell(next, crtc, crtc.Cell + 1);
        pixels[shift..].CopyTo(pixels);
        next[..shift].CopyTo(pixels[(count - shift)..]);
    }

    private void DrawCell(Span<byte> pixels, EgaCrtc crtc, int cell)
    {
        bool isLong = (Memory.Sequencer[1] & LongLoad) != 0;
        int address = crtc.AddressAt(isLong ? cell & ~1 : cell);
        uint planes = Memory.Fetch(address);
        if ((Memory.Graphics[6] & GraphicsMode) == 0)
        {
            DrawCharacter(pixels, crtc, (byte)planes, (byte)(planes >> 8), crtc.IsCursorAt(cell));
        }
        else
        {
            // Loaded every other character, the serializers of the even planes go on with the odd ones' bytes.
            if (isLong) { planes = (cell & 1) != 0 ? (planes >> 8) & 0x00FF00FF : planes & 0x00FF00FF; }
            DrawPixels(pixels, planes);
        }
    }

    private void DrawCharacter(Span<byte> pixels, EgaCrtc crtc, int character, int attribute, bool isCursor)
    {
        int shape = Memory.FetchFont(attribute, character, crtc.RowScan) << 1;
        bool isLine = (_attributeMode & LineGraphics) != 0 && (character & 0xE0) == 0xC0;
        if (isLine) { shape |= (shape >> 1) & 1; }
        if ((_attributeMode & MonochromeAttribute) != 0
            && (attribute & 7) == 1
            && crtc.RowScan == (crtc.Registers[0x14] & 0x1F))
        {
            shape = 0x1FF;
        }

        int background = attribute >> 4;
        if ((_attributeMode & Blink) != 0)
        {
            background &= 7;
            if ((attribute & 0x80) != 0 && IsBlinkOff) { shape = 0; }
        }

        // The cursor is on for 8 frames in 16, and a blinking character for 16 in 32.
        if (isCursor && (Crtc.Fields & 8) == 0) { shape = 0x1FF; }
        byte on = Color(attribute & 0x0F);
        byte off = Color(background);
        for (int pixel = 0; pixel < pixels.Length; pixel++, shape <<= 1)
        {
            pixels[pixel] = (shape & 0x100) != 0 ? on : off;
        }
    }

    private void DrawPixels(Span<byte> pixels, uint planes)
    {
        bool isInterleaved = (Memory.Graphics[5] & Interleave) != 0;
        int blink = (_attributeMode & (Blink | GraphicsAttribute)) == (Blink | GraphicsAttribute) && IsBlinkOff ? 8 : 0;
        for (int pixel = 0; pixel < pixels.Length; pixel++)
        {
            int color = 0;
            if (pixel < 8)
            {
                color = isInterleaved ? InterleavedColor(planes, pixel) : PlaneColor(planes >> (7 - pixel));
            }

            pixels[pixel] = _palette[(color & _planeEnable & 0x0F) ^ blink];
        }
    }

    // Bit 0 of each plane's byte.
    private static int PlaneColor(uint planes)
    {
        planes &= 0x01010101;
        return (int)((planes | (planes >> 7) | (planes >> 14) | (planes >> 21)) & 0x0F);
    }

    // Two bits of a byte make a pixel's low bits, the first four pixels from plane 0 and the others from plane 1;
    // planes 2 and 3 give the high bits the same way.
    private static int InterleavedColor(uint planes, int pixel)
    {
        int shift = ((pixel & 4) << 1) + 6 - ((pixel & 3) * 2);
        uint pair = planes >> shift;
        return (int)((pair & 3) | ((pair >> 14) & 0x0C));
    }

    private byte Color(int attribute) => _palette[attribute & _planeEnable & 0x0F];

    private bool IsBlinkOff => (Crtc.Fields & 0x10) != 0;

    // Blue, green and red are bits 0 to 2, and bit 4 the intensity; the monitor makes dark yellow brown.
    private static int FromRgbi(int color)
    {
        int bright = (color & 0x10) != 0 ? 0x55 : 0;
        int red = ((color & 4) != 0 ? 0xAA : 0) + bright;
        int green = ((color & 2) != 0 ? 0xAA : 0) + bright;
        int blue = ((color & 1) != 0 ? 0xAA : 0) + bright;
        if ((color & 0x17) == 6) { green = 0x55; }
        return (red << 16) | (green << 8) | blue;
    }

    // Each of the primary colors is two thirds of full, and its secondary one, three bits higher, a third.
    private static int FromSixBits(int color)
    {
        int result = 0;
        for (int gun = 0; gun < 3; gun++)
        {
            int level = ((color >> gun) & 1) * 0xAA + ((color >> (gun + 3)) & 1) * 0x55;
            result |= level << (gun * 8);
        }

        return result;
    }

    // Bit 3 is the monochrome monitor's video, and bit 4 its intensity, which does nothing without that.
    private static int FromMonochrome(int color) => (color & 0x18) switch
    {
        0x08 => 0x00AA00,
        0x18 => 0x00FF00,
        _ => 0
    };

    private static uint[] MakeColors(Func<int, int> rgb)
    {
        uint[] result = new uint[64];
        for (int index = 0; index < result.Length; index++)
        {
            uint rgba = ((uint)rgb(index) << 8) | 0xFF;
            result[index] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return result;
    }
}
