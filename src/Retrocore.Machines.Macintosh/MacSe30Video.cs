// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh SE/30's video: 512 x 342 black and white pixels from 64K of memory of its own, which holds two
///  screens, and the interrupt it gives as the video of a NuBus card in slot $E does.
/// </summary>
/// <remarks>
///  <para>
///   The picture's timing is the classic Macintosh's [1]: a pixel each period of the 15.6672 MHz clock, 704 to a line
///   and 370 lines to a frame, of which the 28 blank ones come first here. The main screen starts at <c>$8040</c> of
///   the memory, which the declaration ROM says [2], and the alternate one 32K before. The beam's line is taken from
///   memory as a whole as it starts.
///  </para>
///  <para>
///   The interrupt is requested as vertical blanking starts, while it is enabled, and until it is disabled: the
///   declaration ROM's routine for it ends one by disabling it and enabling it again [2].
///  </para>
///  <para>
///   References: [1] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapter 12; [2] the
///   declaration ROM, 341-0650, at <c>$6E8</c> and <c>$420</c>.
///  </para>
/// </remarks>
public sealed class MacSe30Video : IVideoSource
{
    /// <summary>
    ///  The clocks in a line.
    /// </summary>
    public const int ClocksPerLine = 704;

    /// <summary>
    ///  The clocks in a frame.
    /// </summary>
    public const int ClocksPerFrame = ClocksPerLine * MacVideo.LinesPerFrame;

    /// <summary>
    ///  The size of its memory, in bytes.
    /// </summary>
    public const int MemorySize = 0x1_0000;

    private const int ScreenWidth = 512;
    private const int ScreenHeight = MacVideo.LinesPerFrame - MacVideo.BlankLines;
    private const int BytesPerLine = ScreenWidth / 8;
    private const int AlternateScreen = 0x40;
    private const int MainScreen = 0x8040;
    private const uint Black = 0xFF00_0000;
    private const uint White = 0xFFFF_FFFF;

    private readonly byte[] _ram = new byte[MemorySize];
    private readonly byte[] _scanned = new byte[BytesPerLine * ScreenHeight];
    private ulong _nextLine;
    private int _line = -1;

    /// <inheritdoc/>
    public int Width => ScreenWidth;

    /// <inheritdoc/>
    public int Height => ScreenHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => ClocksPerFrame;

    /// <summary>
    ///  Gets its memory.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets whether the alternate screen shows (VIA 1's vPage2 clear).
    /// </summary>
    public bool ShowsAlternateScreen { get; internal set; }

    /// <summary>
    ///  Gets where in its memory the screen that shows starts.
    /// </summary>
    public int ScreenAddress => ShowsAlternateScreen ? AlternateScreen : MainScreen;

    /// <summary>
    ///  Gets whether it requests its interrupt.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets whether its interrupt is enabled (VIA 1's vSyncEnA clear).
    /// </summary>
    public bool InterruptEnabled
    {
        get;
        internal set
        {
            field = value;
            if (!value) { InterruptRequest = false; }
        }
    }

    /// <summary>
    ///  Runs to a clock.
    /// </summary>
    /// <param name="clock">The clocks since power-up.</param>
    internal void RunTo(ulong clock)
    {
        while (_nextLine <= clock)
        {
            _nextLine += ClocksPerLine;
            _line = _line == MacVideo.LinesPerFrame - 1 ? 0 : _line + 1;
            if (_line == 0 && InterruptEnabled) { InterruptRequest = true; }
            if (_line < MacVideo.BlankLines) { continue; }

            int start = (_line - MacVideo.BlankLines) * BytesPerLine;
            _ram.AsSpan(ScreenAddress + start, BytesPerLine).CopyTo(_scanned.AsSpan(start));
        }
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        ReadOnlySpan<byte> source = scanned ? _scanned : _ram.AsSpan(ScreenAddress, _scanned.Length);
        for (int i = 0; i < source.Length; i++)
        {
            int value = source[i];
            Span<uint> run = output.Slice(i * 8, 8);
            for (int bit = 0; bit < 8; bit++) { run[bit] = (value & (0x80 >> bit)) != 0 ? Black : White; }
        }
    }
}
