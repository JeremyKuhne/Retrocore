// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's picture: the counters that read the screen's and the characters' RAM for it, and what they do to
///  the Z80, which has that RAM on the same lines.
/// </summary>
/// <remarks>
///  <para>
///   Two chains of counters divide the 6.5 MHz of the dots: 416 to a line, which are 208 T-states, and 312 lines to a
///   picture, so 64,896 T-states. The first 256 dots of the first 192 lines read a character every eighth dot and its
///   shape from the second RAM, and shift the eight out after that. The FIELD signal of lines 248 to 255 is the
///   vertical synchronizing pulse and the Z80's INT (B. Wenzel's circuit diagram, Z9 to Z11, Z19 to Z22 and Z25). The
///   manual agrees: the clock that the interrupt counts gains one part in 625 (chapter 24, exercise 2), which is 64,896
///   in place of 65,000.
///  </para>
///  <para>
///   The two RAMs have two addresses each, which A10 tells apart. With A10 set the board holds WAIT while the counters
///   read, and keeps the Z80's address away from the RAM until they are done. With A10 clear the Z80 gets the RAM at
///   once, and a character that the picture loads meanwhile has the byte that the Z80 reads or writes for its eight
///   dots: the manual's "momentary white dots" (chapter 14, exercise 1). A cycle that began in the last T-state before
///   the counters read has the RAM already as WAIT stops it, so it shows its byte along that whole line.
///  </para>
///  <para>
///   The Z80's clock is the dots' halved and inverted (Q2), and the shift register loads in the middle of a T-state's
///   second dot (Z28), just after MREQ falls in T1 or rises in T3. How long a chip's delays are isn't in the diagram:
///   the model takes it that a load in T1 is too early to have the byte, one in T2 has it, and one in T3 has it still,
///   but not after an opcode's fetch, which ends as T3 starts.
///  </para>
/// </remarks>
public sealed class JupiterAceVideo : IVideoSource
{
    /// <summary>
    ///  The T-states in a line.
    /// </summary>
    public const int CyclesPerLine = 208;

    /// <summary>
    ///  The lines in a picture.
    /// </summary>
    public const int LinesPerFrame = 312;

    /// <summary>
    ///  The T-states in a picture.
    /// </summary>
    public const int FrameCycles = CyclesPerLine * LinesPerFrame;

    /// <summary>
    ///  The dots of border shown on each side of the text.
    /// </summary>
    public const int SideBorder = 32;

    /// <summary>
    ///  The lines of border shown above and below the text.
    /// </summary>
    public const int TopBorder = 48;

    /// <summary>
    ///  The characters in a line of text.
    /// </summary>
    public const int Columns = 32;

    /// <summary>
    ///  The lines of text.
    /// </summary>
    public const int Rows = 24;

    /// <summary>
    ///  The size of each of the RAMs.
    /// </summary>
    internal const int RamSize = 0x400;

    private const int PictureWidth = Columns * 8;
    private const int PictureHeight = Rows * 8;
    private const int FrameWidth = PictureWidth + (2 * SideBorder);
    private const int FrameHeight = PictureHeight + (2 * TopBorder);

    // The T-states of a line in which the counters read the RAM, and those of one character.
    private const int ReadingCycles = 128;
    private const int CharacterCycles = 4;

    // The lines of the FIELD signal.
    private const int FieldStart = 248;
    private const int FieldLines = 8;

    private const uint White = 0xFFFFFFFF;

    private static readonly uint s_black = BitConverter.IsLittleEndian ? 0xFF000000 : 0x000000FF;

    private readonly byte[] _screen = new byte[RamSize];
    private readonly byte[] _characters = new byte[RamSize];

    // The dots as the television shows them, a character's eight to a byte, 1 for white.
    private readonly byte[] _dots = new byte[Columns * PictureHeight];

    private int _cycle;

    // Whether the counters read the RAM in the last T-state.
    private bool _wasReading;

    // The Z80's access that has the RAM: whether there is one, whether it has a T3, the characters loaded since it
    // began, the first one's place in the dots, and the byte transferred, or -1 until then.
    private bool _isTaken;
    private bool _hasLastCycle;
    private int _loads;
    private int _firstLoad;
    private int _transferred;

    /// <summary>
    ///  Creates the picture, with its RAM cleared.
    /// </summary>
    internal JupiterAceVideo() { }

    /// <summary>
    ///  Gets the RAM with the codes of the characters on the screen, then the pad.
    /// </summary>
    public Span<byte> Screen => _screen;

    /// <summary>
    ///  Gets the RAM with the shapes of the characters, eight bytes each.
    /// </summary>
    public Span<byte> Characters => _characters;

    /// <summary>
    ///  Gets the screen's RAM for the bus.
    /// </summary>
    internal byte[] ScreenMemory => _screen;

    /// <summary>
    ///  Gets the characters' RAM for the bus.
    /// </summary>
    internal byte[] CharacterMemory => _characters;

    /// <summary>
    ///  Gets the line that the counters are at, 0 for the text's first.
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets the T-state of the line that the counters are at.
    /// </summary>
    public int Cycle => _cycle;

    /// <summary>
    ///  Gets whether the counters read the RAM.
    /// </summary>
    public bool IsReading => _cycle < ReadingCycles && Line < PictureHeight;

    /// <summary>
    ///  Gets whether the board holds the Z80's INT.
    /// </summary>
    public bool InterruptRequest => (uint)(Line - FieldStart) < FieldLines;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => FrameCycles;

    /// <summary>
    ///  Gets the byte that the RAMs leave on the data bus when nothing drives it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Both RAMs' outputs reach the data bus through resistors of 1K, RN1 and RN2, and go on answering the counters,
    ///   so a bit that the character's code and its dots agree on is theirs. Where they don't, the bus is half way, and
    ///   the model takes it for a 1.
    ///  </para>
    /// </remarks>
    internal byte FloatingBus
    {
        get
        {
            byte code = _screen[(((Line >> 3) & 0x1F) * Columns) + ((_cycle / CharacterCycles) & 0x1F)];
            return (byte)(code | _characters[((code & 0x7F) << 3) | (Line & 7)]);
        }
    }

    /// <summary>
    ///  Starts the Z80's access to one of the RAMs, before its T2 runs.
    /// </summary>
    /// <param name="waits">Whether its address gives way to the picture.</param>
    /// <param name="isFetch">Whether it is an opcode's fetch.</param>
    internal void Take(bool waits, bool isFetch)
    {
        _isTaken = !waits || !_wasReading;
        _hasLastCycle = !isFetch;
        _loads = 0;
        _transferred = -1;
    }

    /// <summary>
    ///  Ends an access that a reset broke off.
    /// </summary>
    internal void Release() => _isTaken = false;

    /// <summary>
    ///  Tells the byte that the access transfers, in its T2 or the last T-state that it waits.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Transfer(byte value) => _transferred = value;

    // A character's dots, which bit 7 of its code inverts.
    private static byte Shown(byte dots, byte code) => (code & 0x80) != 0 ? (byte)~dots : dots;

    private byte Shown(int line, int column)
    {
        byte code = _screen[((line >> 3) * Columns) + column];
        return Shown(_characters[((code & 0x7F) << 3) | (line & 7)], code);
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    internal void Tick()
    {
        // A character's dots are loaded in its last T-state.
        _wasReading = IsReading;
        if (_wasReading && _cycle % CharacterCycles == CharacterCycles - 1) { Load(_cycle / CharacterCycles); }
        if (_isTaken && _transferred >= 0) { EndAccess(); }
        if (++_cycle < CyclesPerLine) { return; }
        _cycle = 0;
        if (++Line == LinesPerFrame) { Line = 0; }
    }

    private void Load(int column)
    {
        int place = (Line * Columns) + column;
        if (_isTaken)
        {
            if (_loads++ == 0) { _firstLoad = place; }
            return;
        }

        _dots[place] = Shown(Line, column);
    }

    private void EndAccess()
    {
        if (_hasLastCycle)
        {
            _hasLastCycle = false;
            return;
        }

        _isTaken = false;
        if (_loads == 0) { return; }
        byte value = (byte)_transferred;
        _dots.AsSpan(_firstLoad, _loads).Fill(Shown(value, value));
    }

    /// <summary>
    ///  Renders the picture.
    /// </summary>
    /// <param name="pixels">Exactly <see cref="Width"/> * <see cref="Height"/> * 4 bytes of opaque RGBA.</param>
    /// <param name="scanned">Whether to show what the television last did, and not what is in the RAM.</param>
    /// <exception cref="ArgumentException"><paramref name="pixels"/> has another length.</exception>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, FrameWidth, FrameHeight);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        output.Fill(s_black);
        for (int line = 0; line < PictureHeight; line++)
        {
            Span<uint> row = output.Slice(((line + TopBorder) * FrameWidth) + SideBorder, PictureWidth);
            for (int column = 0; column < Columns; column++)
            {
                int dots = scanned ? _dots[(line * Columns) + column] : Shown(line, column);
                for (int i = 0; i < 8; i++)
                {
                    if ((dots & (0x80 >> i)) != 0) { row[(column * 8) + i] = White; }
                }
            }
        }
    }
}
