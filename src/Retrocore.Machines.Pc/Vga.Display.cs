// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <content>The attribute controller, and the picture.</content>
public sealed partial class Vga
{
    // The attribute controller's registers after the 16 of the palette.
    private const int AttributeMode = 0x10;
    private const int Overscan = 0x11;
    private const int PlaneEnable = 0x12;
    private const int Panning = 0x13;
    private const int ColorSelect = 0x14;

    // Its mode control register.
    private const int GraphicsAttribute = 0x01;
    private const int MonochromeAttribute = 0x02;
    private const int LineGraphics = 0x04;
    private const int Blink = 0x08;
    private const int PanningCompatibility = 0x20;
    private const int WidePixel = 0x40;
    private const int SelectLowColors = 0x80;

    // The graphics controller's mode register's bits for pixels of two and of eight bits, and the miscellaneous one's
    // for graphics.
    private const int Interleave = 0x20;
    private const int ManyColors = 0x40;
    private const int GraphicsMode = 0x01;

    // The most dots of a character, but for the doubling at half speed.
    private const int MaximumPixels = 9;

    private static readonly ulong[] s_pixels = MakePixels();

    private readonly byte[] _attributes = new byte[0x15];

    // What the attribute controller puts out for each of its 16 colors.
    private readonly byte[] _outputs = new byte[16];
    private readonly VgaFrame _scanned = new();
    private VgaFrame? _whole;
    private VgaBeam _beam;
    private int _frameDots;
    private int _cyclesPerFrame = 900 * 449 / 6;
    private int _lastWidth = 8;
    private byte _output;
    private bool _isDark = true;

    /// <inheritdoc/>
    public int Width { get { CatchUp(); return _scanned.Width; } }

    /// <inheritdoc/>
    public int Height { get { CatchUp(); return _scanned.Height; } }

    /// <summary>
    ///  Gets the channel's clocks in a frame, as the last two frames of the same size had them.
    /// </summary>
    public int CyclesPerFrame { get { CatchUp(); return _cyclesPerFrame; } }

    /// <summary>
    ///  Gets whether the attribute controller shows the memory's picture, and not the border's color alone.
    /// </summary>
    public bool IsPictureOn => (_attributeIndex & 0x20) != 0;

    /// <summary>
    ///  Gets the attribute controller's registers: the 16 of the palette, mode control, overscan color, color plane
    ///  enable, horizontal panning and color select.
    /// </summary>
    public ReadOnlySpan<byte> Attributes => _attributes;

    /// <summary>
    ///  Gets the dots of a character: 8 or 9.
    /// </summary>
    public int CharacterPixels => (_memory.Sequencer[1] & NarrowCharacter) != 0 ? 8 : 9;

    private int CharacterDots => (_memory.Sequencer[1] & HalfClock) != 0 ? CharacterPixels * 2 : CharacterPixels;

    // The bits that the registers have.
    private static ReadOnlySpan<byte> AttributeBits =>
    [
        0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F,
        0xEF, 0xFF, 0x3F, 0x0F, 0x0F
    ];

    // What the converters put out now: red in bits 16 to 21, green in 8 to 13 and blue in 0 to 5.
    private int Shown => _isDark || (_memory.Sequencer[1] & ScreenOff) != 0 ? 0 : _dac.Look(_output);

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        CatchUp();
        int width = _scanned.Width;
        int height = _scanned.Height;
        IVideoSource.ThrowIfNotFrame(pixels, width, height);
        ReadOnlySpan<int> from = (scanned ? _scanned : DrawWhole()).Pixels;
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int row = 0; row < height; row++)
        {
            ReadOnlySpan<int> colors = from.Slice(
                ((_scanned.Y + row) * VgaFrame.MaximumWidth) + _scanned.X,
                width);

            Span<uint> line = output.Slice(row * width, width);
            for (int x = 0; x < line.Length; x++) { line[x] = ToRgba(colors[x]); }
        }
    }

    /// <summary>
    ///  Renders the scanned frame.
    /// </summary>
    /// <returns>The frame in RGBA.</returns>
    public byte[] RenderBitmap()
    {
        CatchUp();
        byte[] pixels = new byte[_scanned.Width * _scanned.Height * 4];
        Render(pixels, scanned: true);
        return pixels;
    }

    private uint ToRgba(int color)
    {
        // Six bits to eight, so that 3Fh is all of it.
        uint rgb = (uint)((color << 2) | ((color >> 4) & 0x030303));
        if (Monitor == VgaMonitor.Monochrome) { rgb = ((rgb >> 8) & 0xFF) * 0x010101; }
        uint rgba = (rgb << 8) | 0xFF;
        return BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
    }

    private byte ReadAttribute(int index) => index < _attributes.Length ? _attributes[index] : (byte)0xFF;

    private void WriteAttribute(int index, byte value)
    {
        // With the address's bit 5 on, the picture has the palette's address, and not the processor.
        if (index >= _attributes.Length || (index < 0x10 && IsPictureOn)) { return; }
        _attributes[index] = (byte)(value & AttributeBits[index]);

        // The color select register gives the two highest bits, and can give the two below them.
        int select = _attributes[ColorSelect];
        bool selectsLow = (_attributes[AttributeMode] & SelectLowColors) != 0;
        for (int color = 0; color < _outputs.Length; color++)
        {
            int low = _attributes[color];
            if (selectsLow) { low = (low & 0x0F) | ((select & 3) << 4); }
            _outputs[color] = (byte)(((select & 0x0C) << 4) | low);
        }
    }

    // A frame's end, at the start of its vertical retrace.
    private void EndFrame()
    {
        if (_scanned.End(_beam.Line))
        {
            int parts = (WholeDots * DotParts) + ((Miscellaneous & 0x04) != 0 ? FastParts : SlowParts);
            _cyclesPerFrame = Math.Max((int)((long)_frameDots * DotParts / parts), 1);
        }

        _beam.Line = 0;
        _frameDots = 0;
    }

    // Draws from a copy of the CRT controller until a whole frame has gone by; a stopped or odd one gives up.
    private VgaFrame DrawWhole()
    {
        const int maximumDots = 3 * 900 * 525;
        VgaFrame whole = _whole ??= new();
        Array.Clear(whole.Pixels);
        if (!_isRunning) { return whole; }
        VgaCrtc crtc = _crtc.Clone();
        VgaBeam beam = new() { VerticalSync = crtc.VerticalSync };
        int width = CharacterDots;
        for (int dot = 0, frames = 0; dot < maximumDots; dot += width)
        {
            crtc.Tick();
            if (beam.Advance(width, crtc, whole))
            {
                if (++frames == 2) { break; }

                // What came before the first retrace was at places of its own.
                Array.Clear(whole.Pixels);
                beam.Line = 0;
            }

            Draw(in beam, whole, crtc);
        }

        return whole;
    }

    // Draws the CRT controller's character and gives its first dot, as the attribute controller puts it out, or 0 while
    // the beam is off.
    private byte Draw(in VgaBeam beam, VgaFrame frame, VgaCrtc crtc)
    {
        int count = CharacterPixels;
        bool isHalf = (_memory.Sequencer[1] & HalfClock) != 0;
        int dots = isHalf ? count * 2 : count;
        Span<int> target = frame.At(in beam, dots);
        if (crtc.Blank)
        {
            target.Clear();
            return 0;
        }

        // The screen off bit turns off the converters alone: the BIOS's power-on test sets it and watches the outputs.
        if (!target.IsEmpty) { frame.Measure(in beam, dots); }
        if ((_memory.Sequencer[1] & ScreenOff) != 0)
        {
            target.Clear();
            target = default;
        }

        if (!crtc.DisplayEnable || !IsPictureOn)
        {
            byte border = _attributes[Overscan];
            target.Fill(_dac.Look(border));
            return border;
        }

        if (IsPlain && target.Length == count && PanningAt(crtc) == (0, count == 9 ? 8 : 0))
        {
            return DrawPlain(target, crtc);
        }

        Span<byte> pixels = stackalloc byte[MaximumPixels];
        pixels = pixels[..count];
        DrawCells(pixels, crtc);
        if (target.IsEmpty) { return pixels[0]; }
        if (isHalf)
        {
            for (int pixel = 0; pixel < pixels.Length; pixel++)
            {
                target[pixel * 2] = target[(pixel * 2) + 1] = _dac.Look(pixels[pixel]);
            }
        }
        else
        {
            for (int pixel = 0; pixel < pixels.Length; pixel++) { target[pixel] = _dac.Look(pixels[pixel]); }
        }

        return pixels[0];
    }

    // Draws a character that IsPlain lets through, which is most of the BIOS's modes, straight into the frame.
    private byte DrawPlain(Span<int> target, VgaCrtc crtc)
    {
        uint planes = _memory.Fetch(crtc.AddressAt(crtc.Cell));
        if ((_memory.Graphics[6] & GraphicsMode) == 0)
        {
            (int shape, byte on, byte off) = Character(crtc, planes, crtc.IsCursorAt(crtc.Cell));
            int background = _dac.Look(off);
            int difference = _dac.Look(on) ^ background;
            for (int dot = 0; dot < target.Length; dot++)
            {
                target[dot] = background ^ (difference & -((shape >> (8 - dot)) & 1));
            }

            return (shape & 0x100) != 0 ? on : off;
        }

        int enable = _attributes[PlaneEnable] & 0x0F;
        if (target.Length == 9) { target[8] = _dac.Look(_outputs[0]); }
        if ((_attributes[AttributeMode] & WidePixel) != 0)
        {
            byte first = WideColor(planes, enable);
            target[0] = target[1] = _dac.Look(first);
            for (int dot = 2; dot < 8; dot += 2)
            {
                planes >>= 8;
                target[dot] = target[dot + 1] = _dac.Look(WideColor(planes, enable));
            }

            return first;
        }

        // A byte for each of the eight pixels, the first one's the lowest.
        ulong pixels = PlanarPixels(planes);

        byte output = _outputs[(int)pixels & enable];
        for (int dot = 0; dot < 8; dot++, pixels >>= 8)
        {
            target[dot] = _dac.Look(_outputs[(int)pixels & enable]);
        }

        return output;
    }

    private bool IsPlain => (_memory.Sequencer[1] & HalfClock) == 0 && IsSimpleSerializer;

    // Whether each character loads its own bytes, and graphics pixels use one bit per plane or a whole byte, without blink.
    private bool IsSimpleSerializer
    {
        get
        {
            if ((_memory.Sequencer[1] & (LongLoad | LongestLoad)) != 0) { return false; }
            if ((_memory.Graphics[6] & GraphicsMode) == 0) { return true; }
            int attributes = _attributes[AttributeMode] & (Blink | WidePixel);
            int kind = _memory.Graphics[5] & (Interleave | ManyColors);
            return (attributes, kind) is (0, 0) or (WidePixel, ManyColors);
        }
    }

    private byte WideColor(uint planes, int enable) => (byte)(
        ((_outputs[(planes >> 4) & (uint)enable] & 0x0F) << 4) | (_outputs[planes & (uint)enable] & 0x0F));

    /// <summary>
    ///  Expands the bits of four planes into eight palette indices, leftmost pixel in the low byte.
    /// </summary>
    /// <param name="planes">The four plane bytes, starting with plane zero in the low byte.</param>
    /// <returns>Eight bytes containing the palette indices.</returns>
    internal static ulong PlanarPixels(uint planes)
    {
        return s_pixels[(byte)planes]
            | (s_pixels[(byte)(planes >> 8)] << 1)
            | (s_pixels[(byte)(planes >> 16)] << 2)
            | (s_pixels[planes >> 24] << 3);
    }

    // The bits of a plane's byte in the low bits of eight bytes, the highest bit in the lowest byte.
    private static ulong[] MakePixels()
    {
        ulong[] result = new ulong[256];
        for (int value = 0; value < result.Length; value++)
        {
            for (int pixel = 0; pixel < 8; pixel++)
            {
                result[value] |= (ulong)((value >> (7 - pixel)) & 1) << (pixel * 8);
            }
        }

        return result;
    }

    // The lower part of a split screen can have a 0 of its own.
    private (int Characters, int Dots) PanningAt(VgaCrtc crtc) =>
        crtc.IsSplit && (_attributes[AttributeMode] & PanningCompatibility) != 0
            ? (0, 0)
            : (crtc.BytePanning, _attributes[Panning]);

    // The panning moves the picture to the left, so that the next character's first pixels come in at the right.
    private void DrawCells(Span<byte> pixels, VgaCrtc crtc)
    {
        // With 9 dots 8 is none, and 0 is one. With 8 dots IBM leaves 8 and above undefined, and here they are as 0 to
        // 7. In 256 colors it leaves the odd values undefined, which are as the even ones before them, as Video Seven
        // has it.
        // IBM and Video Seven describe the byte panning for serializers that load at every second or fourth character.
        // Here it moves the picture by whole characters with the others too.
        (int characters, int panning) = PanningAt(crtc);
        int cell = crtc.Cell + characters;
        int count = pixels.Length;
        bool isWide = (_attributes[AttributeMode] & WidePixel) != 0;
        int shift = count == 9 ? (panning >= 8 ? 0 : panning + 1) : panning & (isWide ? 6 : 7);
        DrawCell(pixels, crtc, cell);
        if (shift == 0) { return; }
        Span<byte> next = stackalloc byte[MaximumPixels];
        next = next[..count];
        DrawCell(next, crtc, cell + 1);
        pixels[shift..].CopyTo(pixels);
        next[..shift].CopyTo(pixels[(count - shift)..]);
    }

    private void DrawCell(Span<byte> pixels, VgaCrtc crtc, int cell)
    {
        // The serializers can load at every second or every fourth character, and go on with the other planes' bytes.
        int clocking = _memory.Sequencer[1];
        int later = (clocking & LongestLoad) != 0 ? cell & 3 : (clocking & LongLoad) != 0 ? cell & 1 : 0;
        uint planes = _memory.Fetch(crtc.AddressAt(cell - later));
        if ((_memory.Graphics[6] & GraphicsMode) == 0)
        {
            (int shape, byte on, byte off) = Character(crtc, planes, crtc.IsCursorAt(cell));
            for (int pixel = 0; pixel < pixels.Length; pixel++)
            {
                pixels[pixel] = ((shape >> (8 - pixel)) & 1) != 0 ? on : off;
            }
        }
        else
        {
            DrawPixels(pixels, planes >> (later * 8), crtc);
        }
    }

    // A line of a character, whose code is in plane 0 and whose attribute is in plane 1: its shape, the first dot in
    // bit 8, and what the outputs are where it is 1 and where it is 0.
    private (int Shape, byte On, byte Off) Character(VgaCrtc crtc, uint planes, bool isCursor)
    {
        int character = (byte)planes;
        int attribute = (byte)(planes >> 8);

        // Nine dots, of which the last is the background's, or the eighth again in a line's character.
        int shape = _memory.FetchFont(attribute, character, crtc.RowScan) << 1;
        bool isLine = (_attributes[AttributeMode] & LineGraphics) != 0 && (character & 0xE0) == 0xC0;
        if (isLine) { shape |= (shape >> 1) & 1; }

        // Bits 3 and 7 don't matter for the underline. The color modes put it at a line that their characters lack.
        // With nine dots IBM's is dashed, as it leaves the ninth out but for a line's character.
        if ((attribute & 0x77) == 1 && crtc.IsUnderline) { shape = isLine ? 0x1FF : 0x1FE; }
        int background = attribute >> 4;
        if ((_attributes[AttributeMode] & Blink) != 0)
        {
            background &= 7;
            if ((attribute & 0x80) != 0 && IsBlinkOff(crtc)) { shape = 0; }
        }

        // The cursor is on for 8 frames in 16, and a blinking character for 16 in 32.
        if (isCursor && (crtc.Fields & 8) == 0) { shape = 0x1FF; }
        int enable = _attributes[PlaneEnable] & 0x0F;
        return (shape, _outputs[attribute & enable], _outputs[background & enable]);
    }

    private void DrawPixels(Span<byte> pixels, uint planes, VgaCrtc crtc)
    {
        int mode = _memory.Graphics[5];
        int enable = _attributes[PlaneEnable] & 0x0F;
        Span<int> colors = stackalloc int[MaximumPixels];
        for (int pixel = 0; pixel < 8; pixel++)
        {
            int color = (mode & ManyColors) != 0
                ? HalfColor(planes, pixel)
                : (mode & Interleave) != 0 ? InterleavedColor(planes, pixel) : PlaneColor(planes >> (7 - pixel));

            colors[pixel] = Blinked(color & enable, crtc);
        }

        colors[8] = Blinked(0, crtc);
        if ((_attributes[AttributeMode] & WidePixel) != 0)
        {
            // Two halves of a pixel, the high one first, make all eight outputs. They come out of the palette, as Video
            // Seven's manual says of its status bits, though it says elsewhere that they go past it. With the palette
            // that IBM's BIOS sets for this mode, and that IBM's manual says not to change, both are the same.
            for (int pixel = 0; pixel < 8; pixel += 2)
            {
                int color = ((_outputs[colors[pixel]] & 0x0F) << 4) | (_outputs[colors[pixel + 1]] & 0x0F);
                pixels[pixel] = pixels[pixel + 1] = (byte)color;
            }

            if (pixels.Length == 9) { pixels[8] = _outputs[colors[8]]; }
            return;
        }

        for (int pixel = 0; pixel < pixels.Length; pixel++) { pixels[pixel] = _outputs[colors[pixel]]; }
    }

    // In graphics the blinking is bit 3's: with the monochrome bit it changes every pixel, and otherwise it is on, but
    // for the pixels that have it, which blink. IBM's manual doesn't say, and this is Video Seven's table.
    private int Blinked(int color, VgaCrtc crtc)
    {
        int mode = _attributes[AttributeMode];
        if ((mode & (Blink | GraphicsAttribute)) != (Blink | GraphicsAttribute)) { return color; }
        int blink = IsBlinkOff(crtc) ? 8 : 0;
        return (mode & MonochromeAttribute) != 0 || (color & 8) != 0 ? color ^ blink : color | 8;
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

    // Each plane's byte in turn, its high half first.
    private static int HalfColor(uint planes, int pixel) =>
        (int)((planes >> (((pixel >> 1) * 8) + ((pixel & 1) != 0 ? 0 : 4))) & 0x0F);

    private static bool IsBlinkOff(VgaCrtc crtc) => (crtc.Fields & 0x10) != 0;
}
