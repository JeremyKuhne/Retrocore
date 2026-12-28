// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  What the ZX80's logic chips or the ZX81's ULA do for the picture, whose characters the Z80 fetches, and the
///  television that shows it.
/// </summary>
/// <remarks>
///  <para>
///   The board makes the synchronizing pulses. In both, reading a port with A0 clear, as the ROM does for the keyboard,
///   starts one that lasts until a port is written: the ROM makes the vertical pulse with it. While it lasts, the
///   three-bit count of a character's lines is held at 0; every other pulse counts it.
///  </para>
///  <para>
///   The ZX81's ULA counts 207 T-states to a line, from the last that acknowledged an interrupt. Its horizontal pulse
///   is while that count is 16 to 31. Writing a port with A0 clear makes each such pulse an NMI as well, and writing
///   one with A1 clear stops that; while it goes on, reading the keyboard starts no pulse. (Ferranti's drawing of the
///   ULA, 2C210: the counter is Q21 to Q28, whose reset is at 207, and the count of lines Q29 to Q31.)
///  </para>
///  <para>
///   The ZX80 has no such counter, so it has a horizontal pulse only after an interrupt's acknowledge or a port's use:
///   two flip-flops that opcode fetches clock start it at the second fetch after and end it at the fourth. (The circuit
///   diagram in the ZX80's <i>Assembly Instructions</i>: IC18 and IC19, with IC21 the count of lines.)
///  </para>
///  <para>
///   Each T-state is two dots, and a character's eight are out in the four that a <c>NOP</c> takes. Where there are no
///   characters the picture is white. The television starts a line at a pulse's start, if the last is nearly as long as
///   it should be, or else when it has waited long enough; and the picture at the end of a pulse longer than a line's
///   could be. While it computes, a ZX80 makes no pulses, and a ZX81 in <c>FAST</c> only those of
///   lines, so the television's picture is empty then.
///  </para>
/// </remarks>
public sealed class Zx81Display : IVideoSource
{
    /// <summary>
    ///  The T-states in a line.
    /// </summary>
    public const int CyclesPerLine = 207;

    /// <summary>
    ///  The dots of border shown on each side of the ROM's picture of 256.
    /// </summary>
    public const int SideBorder = 32;

    private const int PictureWidth = 256;
    private const int PictureHeight = 192;
    private const int FrameWidth = PictureWidth + (2 * SideBorder);

    // The count of a line's T-states where the ULA's horizontal pulse starts, and the pulse's length.
    private const int PulseStart = 16;
    private const int PulseLength = 16;

    // The television's shortest line, the longest it waits for, the T-states of the shortest pulse that it takes for a
    // vertical one, and the lines after which it starts another picture without one. Programs with pictures of their own
    // may make more lines than a television's 312: they ask for its vertical hold to be turned, which this one's is.
    private const int ShortestLine = 160;
    private const int LongestLine = 215;
    private const int VerticalPulse = 256;
    private const int MostLines = 400;

    // The T-states from a line's pulse to the first dot of each ROM's picture.
    private const int PictureColumn = 53;
    private const int Zx80PictureColumn = 54;

    private const uint White = 0xFFFFFFFF;

    private static readonly uint s_black = BitConverter.IsLittleEndian ? 0xFF000000 : 0x000000FF;

    private readonly bool _isZx80;

    // The first line shown after a vertical pulse.
    private readonly int _firstLine;

    // The T-state in a line of the ROM's first dot.
    private readonly int _pictureColumn;

    // The dots, 1 for black: of the picture being made, and of the last one whole.
    private byte[] _drawing;
    private byte[] _shown;

    // The television's place.
    private int _line;
    private int _column;
    private int _pulse;
    private bool _wasPulse;

    // The board's: the ULA's count of a line's T-states, and the ZX80's two flip-flops that make its pulse.
    private int _count;
    private bool _isPulseAsked;
    private bool _isPulseReady = true;
    private bool _isLinePulse;
    private bool _isFramePulse;

    /// <summary>
    ///  Creates the display.
    /// </summary>
    /// <param name="isZx80">Whether it is the ZX80's.</param>
    /// <param name="is60Hertz">Whether the ROM makes pictures of 60 Hz.</param>
    internal Zx81Display(bool isZx80, bool is60Hertz)
    {
        const int TopBorder = 48;
        const int TopBorder60 = 24;
        _isZx80 = isZx80;
        _pictureColumn = isZx80 ? Zx80PictureColumn : PictureColumn;
        int top = is60Hertz ? TopBorder60 : TopBorder;
        Height = PictureHeight + (2 * top);
        _firstLine = (is60Hertz ? 32 : 56) - top;
        CyclesPerFrame = CyclesPerLine * (is60Hertz ? 262 : 310);
        _drawing = new byte[FrameWidth * Height];
        _shown = new byte[FrameWidth * Height];
    }

    /// <summary>
    ///  Gets the line of a character that the board shows, 0 to 7.
    /// </summary>
    public int CharacterLine { get; private set; }

    /// <summary>
    ///  Gets whether the ZX81's ULA makes an NMI of every line's pulse, as it does in <c>SLOW</c> while a program runs.
    /// </summary>
    public bool MakesInterrupts { get; private set; }

    /// <summary>
    ///  Gets whether the ULA holds the Z80's NMI.
    /// </summary>
    public bool InterruptRequest => MakesInterrupts && _isLinePulse;

    /// <summary>
    ///  Gets whether reading the keyboard has started a pulse that no port's write has ended, the vertical one or a
    ///  tape's low level.
    /// </summary>
    internal bool IsFramePulse => _isFramePulse;

    /// <summary>
    ///  Gets the pictures the television has finished.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height { get; }

    /// <summary>
    ///  Gets the T-states of a picture as the ROM makes it.
    /// </summary>
    public int CyclesPerFrame { get; }

    /// <summary>
    ///  Does what a port's use does to the picture.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="isWrite">Whether it is written.</param>
    internal void UsePort(ushort port, bool isWrite)
    {
        AskPulse();
        if (isWrite)
        {
            _isFramePulse = false;
            if (_isZx80) { return; }
            if ((port & 1) == 0) { MakesInterrupts = true; }
            if ((port & 2) == 0) { MakesInterrupts = false; }
        }
        else if ((port & 1) == 0 && !MakesInterrupts)
        {
            _isFramePulse = true;
            _isPulseAsked = false;
        }
    }

    /// <summary>
    ///  Does what an interrupt's acknowledge does.
    /// </summary>
    internal void AcknowledgeInterrupt()
    {
        AskPulse();
        _count = -1;
    }

    /// <summary>
    ///  Does what an opcode's fetch does.
    /// </summary>
    internal void Fetch()
    {
        if (!_isZx80) { return; }
        _isLinePulse = _isFramePulse || !_isPulseReady;
        _isPulseReady = !_isPulseAsked;
        if (_isLinePulse) { _isPulseAsked = false; }
    }

    // The ZX80's flip-flop that remembers a use of I/O is held clear while its pulse lasts.
    private void AskPulse() => _isPulseAsked = !_isLinePulse && !_isFramePulse;

    /// <summary>
    ///  Puts a character's dots in the line.
    /// </summary>
    /// <param name="dots">The dots, from bit 7, a 1 for black.</param>
    internal void Show(byte dots)
    {
        int line = _line - _firstLine;
        if (dots == 0 || (uint)line >= (uint)Height || _wasPulse) { return; }
        int column = ((_column - _pictureColumn) * 2) + SideBorder;
        for (int i = 0; i < 8; i++, column++)
        {
            if ((uint)column < FrameWidth) { _drawing[(line * FrameWidth) + column] = (byte)((dots >> (7 - i)) & 1); }
        }
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    internal void Tick()
    {
        if (!_isZx80)
        {
            if (++_count == CyclesPerLine) { _count = 0; }
            _isLinePulse = (uint)(_count - PulseStart) < PulseLength;
        }

        bool pulse = _isLinePulse || _isFramePulse;
        _column++;
        if (pulse)
        {
            _pulse++;
            if (!_wasPulse)
            {
                CharacterLine = (CharacterLine + 1) & 7;
                if (_column >= ShortestLine) { StartLine(); }
            }

            if (_isFramePulse) { CharacterLine = 0; }
        }
        else if (_wasPulse)
        {
            if (_pulse >= VerticalPulse) { StartFrame(); }
            _pulse = 0;
        }

        _wasPulse = pulse;
        if (_column == LongestLine) { StartLine(); }
    }

    private void StartLine()
    {
        _column = 0;
        if (++_line == MostLines) { StartFrame(); }
    }

    private void StartFrame()
    {
        _line = 0;
        (_drawing, _shown) = (_shown, _drawing);
        _drawing.AsSpan().Clear();
        Frames++;
    }

    /// <summary>
    ///  Renders the last whole picture that the television showed. The machine has no other: what is in its memory
    ///  isn't one until the Z80 runs it.
    /// </summary>
    /// <param name="pixels">Exactly <see cref="Width"/> * <see cref="Height"/> * 4 bytes of opaque RGBA.</param>
    /// <param name="scanned">Not used.</param>
    /// <exception cref="ArgumentException"><paramref name="pixels"/> has another length.</exception>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, FrameWidth, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int i = 0; i < output.Length; i++) { output[i] = _shown[i] != 0 ? s_black : White; }
    }
}
