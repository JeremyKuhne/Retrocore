// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using System.Buffers.Binary;
using System.Runtime.InteropServices;
using System.Runtime.Intrinsics;

namespace Retrocore.Machines.Acorn;

/// <summary>
///  The BBC Micro's video: the 6845 addresses RAM and times the picture, and the video ULA turns each byte into pixels
///  through its palette, or passes the SAA5050's teletext through.
/// </summary>
/// <remarks>
///  <para>
///   The ULA's control register (<c>$FE20</c>): bit 0 chooses which of each flashing colour pair shows, bit 1
///   selects teletext, bits 2-3 the pixel rate (2, 4, 8 or 16 MHz: 10, 20, 40 or 80 characters a line), bit 4 the
///   6845's clock (1 or 2 MHz), and bits 5-7 the cursor's width. Its palette (<c>$FE21</c>) maps the 16 logical
///   colours: the high nibble picks one, the low nibble is the physical colour with its bits 0-2 inverted, and bit 3
///   makes it flash, showing the colour itself instead while control bit 0 is set.
///  </para>
///  <para>
///   Each pixel's logical colour is bits 7, 5, 3 and 1 of the byte; then the byte shifts left, a 1 coming in. So a
///   byte holds eight 2-colour pixels, four 4-colour ones or two 16-colour ones, and the operating system programs
///   all the palette entries each mode's pixels can reach. Raster lines 8-15 of a row are blank, the gaps between
///   modes 3 and 6's text rows.
///  </para>
///  <para>
///   The address: in modes 0-6 the 6845's MA0-MA11 are address bits 3-14 and its raster line bits 0-2. When the
///   screen runs past <c>$7FFF</c> (MA12 high), an adder on MA8-MA11 adds 12K, 16K, 22K or 24K, as the addressable
///   latch's C0 and C1 choose, to bring it back into the screen's memory: hardware scrolling. MA13 high selects
///   teletext addressing, <c>$3C00</c> or <c>$7C00</c> up, the adder choosing which.
///  </para>
///  <para>
///   The frame is 704 × 576: 44 µs of each line from 13 µs after the horizontal sync starts, at 16 pixels a
///   microsecond, and 288 lines from the 16th after the vertical sync starts, each two pixels high. With the operating
///   system's horizontal sync it's the 17th after an interlaced picture's vertical sync in the middle of a line.
///   Interlaced fields draw alternate pixel rows; otherwise a line fills both. The operating system's modes start their
///   picture 15 µs and 32 lines after the syncs, so its 40 µs by 256 lines (250 in mode 7) sits inside a border.
///  </para>
/// </remarks>
public sealed partial class BbcVideo : IVideoSource
{
    /// <summary>
    ///  The frame's width in pixels: 44 µs at 16 MHz.
    /// </summary>
    internal const int FrameWidth = 704;

    /// <summary>
    ///  The frame's height in pixels: 288 lines, two rows each.
    /// </summary>
    internal const int FrameHeight = 576;

    private const int FirstCycle = 26;
    private const int FirstLine = 16;

    // Half a line of 64 µs, in 2 MHz cycles.
    private const int HalfLine = 64;

    // The characters teletext's data lags its address by, through the latch and the SAA5050: three, as beebjit's
    // pipeline has it, which the MOS's mode 7 cursor matches with a cursor skew of 2 and the cursor's segment 1.
    private const int TeletextDelay = 3;

    // The control register's bit for each character of the cursor, from the 6845's cursor output: segment 0 (bit 7)
    // the first, segment 1 (bit 6) the second, and segment 2 (bit 5) the third and fourth.
    private static readonly int[] s_cursorSegments = [0x80, 0x40, 0x20, 0x20];
    private static readonly uint[] s_rgbaColours = CreateRgbaColours();

    // At 1 MHz the sixteen output pixels sample twelve teletext dots: bit 11 - ((pixel * 3) >> 2).
    private static readonly Vector256<uint> s_teletextLeft =
        Vector256.Create(0x800u, 0x800u, 0x400u, 0x200u, 0x100u, 0x100u, 0x080u, 0x040u);
    private static readonly Vector256<uint> s_teletextRight =
        Vector256.Create(0x020u, 0x020u, 0x010u, 0x008u, 0x004u, 0x004u, 0x002u, 0x001u);

    private readonly byte[] _ram;
    private readonly int _ramMask;

    // The frame as the beam leaves it, and a row more: what the row that the beam is on had in the last frame.
    private readonly uint[] _scanned = new uint[FrameWidth * (FrameHeight + 1)];
    private readonly byte[] _palette = new byte[16];
    private readonly byte[] _colours = new byte[16];
    private readonly Hd6845S _crtc = new();
    private BbcTeletext _teletext;
    private BbcBeam _beam;

    /// <summary>
    ///  Gets opaque black packed for native <see cref="uint"/> RGBA writes.
    /// </summary>
    internal static uint BlackRgba => s_rgbaColours[0];

    /// <summary>
    ///  Creates the video.
    /// </summary>
    /// <param name="ram">RAM, which the 6845 addresses.</param>
    /// <param name="characters">The SAA5050's character ROM.</param>
    internal BbcVideo(byte[] ram, ReadOnlySpan<byte> characters)
    {
        _ram = ram;
        _ramMask = ram.Length - 1;
        _teletext = new(characters);
        _scanned.AsSpan().Fill(BlackRgba);
        for (int index = 0; index < 16; index++) { _colours[index] = 7; }
    }

    /// <summary>
    ///  Gets the 6845. Get it again after running the machine, rather than keep it.
    /// </summary>
    public Hd6845S Crtc
    {
        get
        {
            CatchUp();

            // Its registers may be written, which the next cycle then sees.
            _due = 1;
            return _crtc;
        }
    }

    /// <summary>
    ///  Gets the 6845's vertical sync, which <see cref="Advance"/> keeps right without catching up.
    /// </summary>
    internal bool VerticalSync => _crtc.VerticalSync;

    /// <summary>
    ///  Gets the video ULA's control register.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets the screen wrap, the addressable latch's C0 (bit 0) and C1 (bit 1).
    /// </summary>
    public int ScreenWrap
    {
        get;
        internal set
        {
            if (field == value) { return; }
            CatchUp();
            field = value;
            FindNextSync();
        }
    }

    /// <summary>
    ///  Gets whether the 6845 runs at 2 MHz (modes 0-3) rather than 1 MHz.
    /// </summary>
    public bool FastClock => (Control & 0x10) != 0;

    /// <summary>
    ///  Gets whether the ULA shows the teletext chip's output.
    /// </summary>
    public bool Teletext => (Control & 0x02) != 0;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => BbcTiming.CyclesPerFrame + (_crtc.Interlaced ? HalfLine : 0);

    /// <summary>
    ///  Gets a palette entry as written: the physical colour, inverted, in bits 0-2, and bit 3 to flash.
    /// </summary>
    /// <param name="logical">The logical colour, 0-15.</param>
    /// <returns>The entry.</returns>
    public byte Palette(int logical) => _palette[logical];

    /// <summary>
    ///  Gets the physical colour a logical colour shows now: bit 0 red, bit 1 green, bit 2 blue.
    /// </summary>
    /// <param name="logical">The logical colour, 0-15.</param>
    /// <returns>The colour.</returns>
    public int PhysicalColour(int logical) => _colours[logical];

    /// <summary>
    ///  Gets the RAM address the 6845's address and raster line select, through the wrap-around adder.
    /// </summary>
    /// <param name="address">The 6845's 14-bit address.</param>
    /// <param name="line">The raster line.</param>
    /// <returns>The RAM address.</returns>
    public int ScreenAddress(int address, int line)
    {
        // The adder's B inputs come from NAND gates of C0, C1 and MA12; with MA12 low they are all high, and with the
        // carry in the sum is MA8-MA11 unchanged. Its A inputs are MA8-MA11; the sum is address bits 11-14.
        int c0 = ScreenWrap & 1;
        int c1 = (ScreenWrap >> 1) & 1;
        int ma12 = (address >> 12) & 1;
        int b1 = ~(c1 & c0 & ma12) & 1;
        int b3 = ~(c0 & ma12) & 1;
        int b2 = ~(c1 & b3 & ma12) & 1;
        int b4 = ~(b3 & ma12) & 1;
        int sum = (((address >> 8) & 0x0F) + (b1 | (b2 << 1) | (b3 << 2) | (b4 << 3)) + 1) & 0x0F;

        int result = (address & 0x2000) != 0
            ? 0x3C00 | (address & 0x3FF) | ((sum & 8) << 11)
            : ((address & 0xFF) << 3) | (sum << 11) | (line & 7);

        return result & _ramMask;
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        CatchUp();
        if (scanned)
        {
            ReadOnlySpan<uint> last = _scanned.AsSpan(FrameWidth * FrameHeight);
            MemoryMarshal.AsBytes(_scanned.AsSpan(0, FrameWidth * FrameHeight)).CopyTo(pixels);

            // From the beam on, its row still shows the last frame, as the rows below it do.
            int y = _beam.PixelRow;
            if (y < 0) { return; }
            int drawn = _beam.Cycle + (FastClock || !_phase ? 1 : 2);
            int x = Math.Clamp((drawn - FirstCycle) * 8, 0, FrameWidth);
            MemoryMarshal.AsBytes(last[x..]).CopyTo(pixels[(((y * FrameWidth) + x) * 4)..]);
            return;
        }

        // Draw a whole frame, both fields if interlaced, from copies of the 6845 and the teletext chip.
        // Opaque black where the beam does not reach, as the scanned frame starts.
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        output.Fill(BlackRgba);
        Hd6845S crtc = _crtc.Clone();
        BbcTeletext teletext = _teletext.Clone();
        BbcBeam beam = default;
        int fields = 0;
        bool sync = crtc.VerticalSync;
        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 3 && fields < 3; cycle++)
        {
            beam.Cycle++;
            if (!FastClock && (cycle & 1) == 0) { continue; }
            crtc.Tick();
            Draw(ref beam, output, crtc, teletext);
            if (crtc.VerticalSync && !sync) { fields++; }
            sync = crtc.VerticalSync;
        }
    }

    /// <summary>
    ///  Renders the scanned frame.
    /// </summary>
    /// <returns>704×576 RGBA.</returns>
    public byte[] RenderBitmap()
    {
        byte[] pixels = new byte[FrameWidth * FrameHeight * 4];
        Render(pixels, scanned: true);
        return pixels;
    }

    /// <summary>
    ///  Writes the ULA's control register (<paramref name="register"/> even) or its palette (odd).
    /// </summary>
    /// <param name="register">The register select.</param>
    /// <param name="value">The value.</param>
    internal void Write(int register, byte value)
    {
        CatchUp();
        bool isHalfway = !FastClock && _phase;
        int rate = PixelRate;
        bool wasTeletext = Teletext;
        if ((register & 1) == 0)
        {
            Control = value;
        }
        else
        {
            _palette[value >> 4] = (byte)(value & 0x0F);
        }

        for (int logical = 0; logical < 16; logical++)
        {
            byte entry = _palette[logical];
            _colours[logical] = (byte)(((entry & 8) != 0 && (Control & 1) != 0 ? entry : entry ^ 7) & 7);
        }

        if (isHalfway && !FastClock) { DrawSecondHalf(rate, wasTeletext); }
        if ((register & 1) == 0) { FindNextSync(); }
    }

    private int PixelRate => (Control >> 2) & 3;

    private void Draw(ref BbcBeam beam, Span<uint> frame, Hd6845S crtc, BbcTeletext teletext)
    {
        bool horizontal = crtc.HorizontalSync;
        if (horizontal && !beam.HorizontalSync)
        {
            beam.Cycle = 0;
            beam.Line++;
            beam.Clear(frame);
        }

        beam.HorizontalSync = horizontal;

        bool vertical = crtc.VerticalSync;
        if (vertical && !beam.VerticalSync)
        {
            // The even field's sync comes in the middle of a line, and that field ends with a line more, so the odd
            // field's picture after it is half a line below, on the pixel rows between. When the line's horizontal sync
            // came after its start and by its middle, the line is counted already.
            beam.OddField = crtc.Interlaced && !crtc.OddField;
            beam.Line = beam.OddField && beam.Cycle >= HalfLine ? -FirstLine - 1 : -FirstLine;
            teletext.StartField();
        }

        beam.VerticalSync = vertical;
        beam.Interlaced = crtc.Interlaced;

        // The skews let the picture lag the address while the byte goes through the latches and, for teletext, the
        // SAA5050: the address, raster line and display enable go down the same pipeline, as long as the path's delay.
        // Teletext's is the hardware's own three characters, which the MOS's mode 7 cursor matches with its skew of 2
        // and segment 1, so turning the cursor off (skew 3) does not move the text; the graphics path lags as long as
        // the display skew. The cursor is looked for at the character too: R8 holds back what was found.
        int address = crtc.Address;
        int line = crtc.RowAddress;
        beam.Push(address, line, crtc.EndsDisplayed, crtc.ShowsCursor(address, line));
        // A display skew of 3 is no delay with the display off; teletext's own delay of 3 is a delay.
        int skew = Teletext ? TeletextDelay : crtc.DisplaySkew == 3 ? 0 : crtc.DisplaySkew;
        (address, line, bool display) = beam.Delayed(skew);
        if (crtc.DisplaySkew == 3) { display = false; }
        if (display && !beam.Display) { teletext.StartLine(); }
        beam.Display = display;

        // Without a skew, a display enable that goes off halfway shows the character's first half.
        bool isHalf = !Teletext && crtc.EndsDisplayHalfway;
        display |= isHalf;

        // The cursor's four characters start with the 6845's cursor output; the control register picks which show.
        if (crtc.CursorSkew != 3 && beam.HasCursor(crtc.CursorSkew)) { beam.CursorLeft = s_cursorSegments.Length; }

        beam.CursorSegment = 0;
        if (beam.CursorLeft > 0)
        {
            beam.CursorSegment = s_cursorSegments[s_cursorSegments.Length - beam.CursorLeft];
            beam.CursorLeft--;
        }

        bool cursor = (Control & beam.CursorSegment) != 0;

        int width = FastClock ? 8 : 16;
        int x = (beam.Cycle - FirstCycle) * 8;
        Span<uint> row = beam.Row(frame, x, width);

        if (Teletext)
        {
            int code = display ? _ram[ScreenAddress(address, line)] & 0x7F : 0x40;
            ushort dots = beam.Dots = teletext.Character(code, (line & 1) != 0);
            if (row.IsEmpty) { return; }
            if (!display)
            {
                row.Fill(BlackRgba);
                return;
            }

            DrawTeletext(row, dots, teletext, cursor);
            return;
        }

        if (row.IsEmpty) { return; }
        int invert = cursor ? 7 : 0;
        if (!display || (line & 8) != 0)
        {
            row.Fill(s_rgbaColours[display ? invert : 0]);
        }
        else
        {
            DrawBitmap(row, _ram[ScreenAddress(address, line)], invert);
        }

        if (isHalf) { row[(width / 2)..].Fill(BlackRgba); }
    }

    // Draws the second half of a 1 MHz character again, as the ULA is written in its first: the ULA's output changes at
    // 2 MHz, whatever the 6845's clock.
    private void DrawSecondHalf(int firstRate, bool wasTeletext)
    {
        int skew = Teletext ? TeletextDelay : _crtc.DisplaySkew;
        (int address, int line, bool display) = _beam.Delayed(Teletext || skew != 3 ? skew : 0);
        display &= _crtc.DisplaySkew != 3;
        if (Teletext && !wasTeletext)
        {
            // The chip wasn't asked for this character yet.
            int code = display ? _ram[ScreenAddress(address, line)] & 0x7F : 0x40;
            _beam.Dots = _teletext.Character(code, (line & 1) != 0);
        }

        Span<uint> row = _beam.Row(_scanned, (_beam.Cycle - FirstCycle) * 8, 16);
        if (row.IsEmpty) { return; }
        bool cursor = (Control & _beam.CursorSegment) != 0;
        int invert = cursor ? 7 : 0;
        if (!display)
        {
            row[8..].Fill(BlackRgba);
        }
        else if (Teletext)
        {
            Span<uint> whole = stackalloc uint[16];
            DrawTeletext(whole, _beam.Dots, _teletext, cursor);
            whole[8..].CopyTo(row[8..]);
        }
        else if ((line & 8) != 0)
        {
            row[8..].Fill(s_rgbaColours[invert]);
        }
        else
        {
            // The byte was shifted at the rate there was.
            int data = (_ram[ScreenAddress(address, line)] << 16) | 0xFFFF;
            DrawBitmapOctet(row[8..], data << (1 << firstRate), PixelRate, invert);
        }
    }

    // Draws a character of the teletext chip's, 8 or 16 pixels.
    private static void DrawTeletext(Span<uint> row, ushort dots, BbcTeletext teletext, bool cursor)
    {
        uint foreground = s_rgbaColours[(teletext.Foreground ^ (cursor ? 7 : 0)) & 7];
        uint background = s_rgbaColours[(teletext.Background ^ (cursor ? 7 : 0)) & 7];
        if (row.Length == 16 && Vector256.IsHardwareAccelerated)
        {
            Vector256<uint> dotVector = Vector256.Create((uint)dots);
            Vector256<uint> fg = Vector256.Create(foreground);
            Vector256<uint> bg = Vector256.Create(background);
            ref uint pixels = ref MemoryMarshal.GetReference(row);
            Vector256<uint> left = Vector256.Equals(dotVector & s_teletextLeft, s_teletextLeft);
            Vector256<uint> right = Vector256.Equals(dotVector & s_teletextRight, s_teletextRight);
            Vector256.ConditionalSelect(left, fg, bg).StoreUnsafe(ref pixels);
            Vector256.ConditionalSelect(right, fg, bg).StoreUnsafe(ref pixels, 8);
            return;
        }

        int shift = row.Length == 8 ? 1 : 2;
        for (int pixel = 0; pixel < row.Length; pixel++)
        {
            int half = 11 - ((pixel * 3) >> shift);
            row[pixel] = (dots & (1 << half)) != 0 ? foreground : background;
        }
    }

    // Draws the pixels of a byte, 8 or 16 of them.
    private void DrawBitmap(Span<uint> row, byte value, int invert)
    {
        // The ULA shifts in ones after the memory byte. Place them below the byte so each pixel can tap its bits.
        int data = (value << 16) | 0xFFFF;
        int rate = PixelRate;
        DrawBitmapOctet(row, data, rate, invert);
        if (row.Length == 16)
        {
            DrawBitmapOctet(row[8..], data << (1 << rate), rate, invert);
        }
    }

    private void DrawBitmapOctet(Span<uint> row, int data, int rate, int invert)
    {
        switch (rate)
        {
            case 0:
                row[0] = row[1] = row[2] = row[3] = row[4] = row[5] = row[6] = row[7] = BitmapColour(data, invert);
                break;
            case 1:
                row[0] = row[1] = row[2] = row[3] = BitmapColour(data, invert);
                row[4] = row[5] = row[6] = row[7] = BitmapColour(data << 1, invert);
                break;
            case 2:
                row[0] = row[1] = BitmapColour(data, invert);
                row[2] = row[3] = BitmapColour(data << 1, invert);
                row[4] = row[5] = BitmapColour(data << 2, invert);
                row[6] = row[7] = BitmapColour(data << 3, invert);
                break;
            default:
                row[0] = BitmapColour(data, invert);
                row[1] = BitmapColour(data << 1, invert);
                row[2] = BitmapColour(data << 2, invert);
                row[3] = BitmapColour(data << 3, invert);
                row[4] = BitmapColour(data << 4, invert);
                row[5] = BitmapColour(data << 5, invert);
                row[6] = BitmapColour(data << 6, invert);
                row[7] = BitmapColour(data << 7, invert);
                break;
        }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private uint BitmapColour(int data, int invert)
    {
        int logical = ((data >> 20) & 8) | ((data >> 19) & 4) | ((data >> 18) & 2) | ((data >> 17) & 1);
        return s_rgbaColours[_colours[logical] ^ invert];
    }

    private static uint[] CreateRgbaColours()
    {
        uint[] colours = new uint[8];
        for (int colour = 0; colour < colours.Length; colour++)
        {
            uint red = (colour & 1) != 0 ? 0xFFu : 0u;
            uint green = (colour & 2) != 0 ? 0xFFu : 0u;
            uint blue = (colour & 4) != 0 ? 0xFFu : 0u;
            uint rgba = (red << 24) | (green << 16) | (blue << 8) | 0xFFu;
            colours[colour] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return colours;
    }
}
