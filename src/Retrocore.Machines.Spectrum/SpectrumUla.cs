// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The video half of the Spectrum's ULA: the picture, the frame interrupt, and the clock it stops when the Z80 wants
///  the RAM that the picture is read from.
/// </summary>
/// <remarks>
///  <para>
///   The picture is 256 by 192 dots in a border of one colour. Its bitmap is 6K, eight dots to a byte from bit 7, whose
///   address has the line's bits in the order 7, 6, 2, 1, 0, 5, 4, 3; after it come 768 attributes, one to each square
///   of eight by eight: the ink in bits 0 to 2, the paper in 3 to 5, bit 6 for bright and bit 7 for flashing, which
///   swaps ink and paper (<i>ZX Spectrum BASIC Programming</i>, chapters 16 and 24).
///  </para>
///  <para>
///   In each line of the picture the ULA reads the RAM for the first four of every eight T-states: a byte of bitmap,
///   its attribute, the next byte of bitmap and its attribute. The Z80 can't use that RAM then, so if it is about to,
///   the ULA stops its clock until its reads are done (<i>Servicing Manual for ZX Spectrum</i>, 3.8 and 4.5.6).
///   Its data bus and the Z80's are joined through resistors (4.5.7). The gate array of the +2A and +3 holds the Z80
///   with WAIT instead, as an access to that RAM starts, for seven of every eight T-states
///   (<see cref="SpectrumTiming.HasGateArray"/>).
///  </para>
///  <para>
///   The border's colour is taken for eight dots at a time, for the first eight above the picture of a 48K machine
///   from an OUT after which T-state 14339, 14340, 14341 or 14342 comes (<i>48K ZX Spectrum Technical Information</i>,
///   comp.sys.sinclair FAQ). The documents don't say that squares flash every 16 frames, when in a line the reads
///   are, how long each kind of access waits or that a port that nothing answers reads what the ULA is reading; these
///   were measured by running programs on MAME (SpectrumOracleTests).
///  </para>
///  <para>
///   The frame here is 352 by 296 dots: the picture with 48 of border on its left, right and top and 56 below.
///  </para>
/// </remarks>
public sealed class SpectrumUla : IVideoSource
{
    /// <summary>
    ///  The dots of border shown on each side of the picture.
    /// </summary>
    public const int SideBorder = 48;

    /// <summary>
    ///  The lines of border shown above the picture.
    /// </summary>
    public const int TopBorder = 48;

    /// <summary>
    ///  The lines of border shown below the picture.
    /// </summary>
    public const int BottomBorder = 56;

    private const int PictureWidth = 256;
    private const int PictureHeight = 192;
    private const int FrameWidth = PictureWidth + (2 * SideBorder);
    private const int FrameHeight = PictureHeight + TopBorder + BottomBorder;
    private const int PictureCycles = PictureWidth / 2;
    private const int BitmapSize = 0x1800;

    // The T-states by which the ULA's reads and the stopping of the clock come before or after the dots they are for.
    private const int FetchDelay = 2;
    private const int HoldLead = 1;

    // The frames between flashing's changes.
    private const int FlashFrames = 16;

    private static readonly uint[] s_palette = CreatePalette();

    // Colours, 0 to 7 and 8 to 15 bright.
    private readonly byte[] _frame = new byte[FrameWidth * FrameHeight];

    private readonly int _firstLine;
    private readonly int _firstColumn;
    private byte[] _memory;

    // The place in the frame of the T-state that comes next: its line and column count from the frame's first dot.
    private int _line;
    private int _column;
    private byte _bitmap;
    private bool _flashed;

    // The last byte that a gate array read for the picture, or that the Z80 read or wrote in its RAM.
    private byte _latch = 0xFF;

    /// <summary>
    ///  Creates the ULA at the start of a frame.
    /// </summary>
    /// <param name="timing">The machine's timing.</param>
    /// <param name="memory">The 16K of RAM that holds the picture.</param>
    internal SpectrumUla(SpectrumTiming timing, byte[] memory)
    {
        Timing = timing;
        _memory = memory;
        int first = timing.PictureStart - (TopBorder * timing.CyclesPerLine) - (SideBorder / 2);
        _firstLine = first / timing.CyclesPerLine;
        _firstColumn = first % timing.CyclesPerLine;
        Reset();
    }

    /// <summary>
    ///  Gets the machine's timing.
    /// </summary>
    public SpectrumTiming Timing { get; }

    /// <summary>
    ///  Gets the T-state in the frame that runs next, from 0, in which the interrupt starts.
    /// </summary>
    public int Cycle { get; private set; }

    /// <summary>
    ///  Gets the frames finished.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <summary>
    ///  Gets or sets the border's colour, 0 to 7.
    /// </summary>
    public byte Border { get; set; }

    /// <summary>
    ///  Gets whether the Z80's INT is held.
    /// </summary>
    public bool InterruptRequest => Cycle < Timing.InterruptLength;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => Timing.CyclesPerFrame;

    /// <summary>
    ///  Gets whether the ULA stops the Z80's clock in the T-state that runs next.
    /// </summary>
    /// <param name="phase">What the Z80 does in it.</param>
    /// <param name="shared">Whether the address on its bus is in the RAM shared with the picture.</param>
    /// <param name="port">Whether that address is one of the ULA's port, when it is a port's.</param>
    /// <returns>Whether the clock stops.</returns>
    internal bool HoldsClock(Z80BusPhase phase, bool shared, bool port)
    {
        bool wanted = phase switch
        {
            Z80BusPhase.Idle => shared,
            Z80BusPhase.Memory => false,
            _ => port ? phase == Z80BusPhase.PortRequest : shared
        };

        return wanted && IsReading(_column);
    }

    /// <summary>
    ///  Gets whether a +2A's or +3's gate array makes a memory cycle in its RAM wait if the cycle's T1 runs next: in
    ///  seven of every eight T-states of a line of the picture, from <see cref="SpectrumTiming.WaitStart"/>.
    /// </summary>
    /// <param name="waits">Whether the cycle waits already, which it then does until the eighth.</param>
    /// <returns>Whether it waits.</returns>
    internal bool HoldsMemory(bool waits)
    {
        int column = _column - (SideBorder / 2) + Timing.PictureStart - Timing.WaitStart;
        return (uint)(_line - TopBorder) < PictureHeight
            && (waits || (uint)column < Timing.WaitLength)
            && (column & 7) != 1;
    }

    /// <summary>
    ///  Gets what the ULA's reads leave on the data bus for a Z80 that reads a port in the T-state that runs next.
    /// </summary>
    /// <param name="shared">Whether the port's address is in the RAM shared with the picture.</param>
    /// <returns>The byte the ULA reads as the Z80 takes the data, or <c>$FF</c> if it reads none.</returns>
    /// <remarks>
    ///  <para>
    ///   The Z80 takes the data in the T-state after, its cycle's last, for which the ULA can stop its clock once more.
    ///  </para>
    /// </remarks>
    internal byte ReadFloatingBus(bool shared)
    {
        int column = _column + 1;
        while (shared && IsReading(column)) { column++; }

        int line = _line - TopBorder;
        int fetch = column - (SideBorder / 2) - FetchDelay;
        if ((uint)line >= PictureHeight || (uint)fetch >= PictureCycles || (fetch & 7) >= 4) { return 0xFF; }
        int square = ((fetch >> 3) * 2) + ((fetch >> 1) & 1);
        return _memory[(fetch & 1) == 0 ? BitmapAddress(line, square) : AttributeAddress(line, square)];
    }

    /// <summary>
    ///  Gets what a +2A's or +3's gate array has for a Z80 that reads a port in the T-state that runs next: the byte it
    ///  reads for the picture in that T-state, or the last that it or the Z80 had in its RAM.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte ReadLatch()
    {
        int line = _line - TopBorder;
        int fetch = _column - (SideBorder / 2) - FetchDelay;
        if ((uint)line >= PictureHeight || (uint)fetch >= PictureCycles || (fetch & 7) >= 4) { return _latch; }
        int square = ((fetch >> 3) * 2) + ((fetch >> 1) & 1);
        return _memory[(fetch & 1) == 0 ? BitmapAddress(line, square) : AttributeAddress(line, square)];
    }

    /// <summary>
    ///  Tells a +2A's or +3's gate array the byte that the Z80 read or wrote in its RAM.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Latch(byte value) => _latch = value;

    // Whether the ULA keeps the Z80 from the RAM in a T-state of this line.
    private bool IsReading(int column)
    {
        column += HoldLead - (SideBorder / 2);
        return (uint)(_line - TopBorder) < PictureHeight && (uint)column < PictureCycles && (column & 7) < 6;
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    internal void Tick()
    {
        // Eight dots of border, whose colour is taken a T-state after the four they go out in, or the reads.
        int line = _line - TopBorder;
        int column = _column - (SideBorder / 2);
        bool pictureLine = (uint)line < PictureHeight;
        if ((_column & 3) == 0
            && (uint)_line < FrameHeight
            && (uint)(_column - 4) < FrameWidth / 2
            && !(pictureLine && (uint)(column - 4) < PictureCycles))
        {
            _frame.AsSpan((_line * FrameWidth) + ((_column - 4) * 2), 8).Fill(Border);
        }

        int fetch = column - FetchDelay;
        if (pictureLine && (uint)fetch < PictureCycles && (fetch & 7) < 4)
        {
            int square = ((fetch >> 3) * 2) + ((fetch >> 1) & 1);
            if ((fetch & 1) == 0)
            {
                _latch = _bitmap = _memory[BitmapAddress(line, square)];
            }
            else
            {
                _latch = _memory[AttributeAddress(line, square)];
                Draw(
                    _frame.AsSpan(((line + TopBorder) * FrameWidth) + SideBorder + (square * 8), 8),
                    _bitmap,
                    _latch);
            }
        }

        Cycle++;
        if (++_column == Timing.CyclesPerLine)
        {
            _column = 0;
            _line++;
        }

        if (Cycle == Timing.CyclesPerFrame)
        {
            Cycle = 0;
            Frames++;
            _flashed = (Frames / FlashFrames & 1) != 0;
            StartFrame();
        }
    }

    /// <summary>
    ///  Runs to a place in the frame.
    /// </summary>
    /// <param name="cycle">The T-state to run next.</param>
    internal void MoveTo(int cycle)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)cycle, (uint)Timing.CyclesPerFrame, nameof(cycle));
        while (Cycle != cycle) { Tick(); }
    }

    /// <summary>
    ///  Goes back to the start of a frame.
    /// </summary>
    internal void Reset()
    {
        Cycle = 0;
        StartFrame();
    }

    /// <summary>
    ///  Shows another 16K of RAM.
    /// </summary>
    /// <param name="memory">The RAM.</param>
    internal void Show(byte[] memory) => _memory = memory;

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, FrameWidth, FrameHeight);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        byte[] frame = _frame;
        if (!scanned)
        {
            frame = new byte[FrameWidth * FrameHeight];
            Array.Fill(frame, Border);
            for (int line = 0; line < PictureHeight; line++)
            {
                for (int square = 0; square < PictureWidth / 8; square++)
                {
                    Draw(
                        frame.AsSpan(((line + TopBorder) * FrameWidth) + SideBorder + (square * 8), 8),
                        _memory[BitmapAddress(line, square)],
                        _memory[AttributeAddress(line, square)]);
                }
            }
        }

        for (int i = 0; i < output.Length; i++) { output[i] = s_palette[frame[i]]; }
    }

    /// <summary>
    ///  Gets the place in the picture's RAM of a byte of its bitmap.
    /// </summary>
    /// <param name="line">The line, 0 to 191.</param>
    /// <param name="square">The byte in the line, 0 to 31.</param>
    /// <returns>The offset.</returns>
    public static int BitmapAddress(int line, int square) =>
        ((line & 0xC0) << 5) | ((line & 0x07) << 8) | ((line & 0x38) << 2) | square;

    /// <summary>
    ///  Gets the place in the picture's RAM of a square's attribute.
    /// </summary>
    /// <param name="line">The line, 0 to 191.</param>
    /// <param name="square">The square in the line, 0 to 31.</param>
    /// <returns>The offset.</returns>
    public static int AttributeAddress(int line, int square) => BitmapSize + ((line >> 3) * 32) + square;

    private void StartFrame()
    {
        _line = -_firstLine;
        _column = -_firstColumn;
        if (_column < 0)
        {
            _column += Timing.CyclesPerLine;
            _line--;
        }
    }

    private void Draw(Span<byte> dots, byte bitmap, byte attribute)
    {
        int bright = (attribute >> 3) & 8;
        byte ink = (byte)(bright | (attribute & 7));
        byte paper = (byte)(bright | ((attribute >> 3) & 7));
        if ((attribute & 0x80) != 0 && _flashed) { (ink, paper) = (paper, ink); }
        for (int i = 0; i < 8; i++) { dots[i] = (bitmap & (0x80 >> i)) != 0 ? ink : paper; }
    }

    // Bit 0 is blue, 1 red and 2 green.
    private static uint[] CreatePalette()
    {
        uint[] palette = new uint[16];
        Span<byte> bytes = MemoryMarshal.AsBytes(palette.AsSpan());
        for (int colour = 0; colour < palette.Length; colour++)
        {
            byte level = (byte)(colour >= 8 ? 0xFF : 0xBF);
            bytes[colour * 4] = (colour & 2) != 0 ? level : (byte)0;
            bytes[(colour * 4) + 1] = (colour & 4) != 0 ? level : (byte)0;
            bytes[(colour * 4) + 2] = (colour & 1) != 0 ? level : (byte)0;
            bytes[(colour * 4) + 3] = 0xFF;
        }

        return palette;
    }
}
