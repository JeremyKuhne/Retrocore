// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The displayed lines of a frame that the <see cref="C128Vdc"/> scanned, in runs drawn with the same registers.
/// </summary>
internal sealed class C128VdcFrame
{
    private const int RegisterCount = 0x40;

    private C128VdcLine[] _lines = new C128VdcLine[256];
    private byte[] _registers = new byte[4 * RegisterCount];
    private int[] _firsts = new int[4];

    /// <summary>
    ///  Gets the displayed lines.
    /// </summary>
    public int Count { get; private set; }

    /// <summary>
    ///  Gets the runs of lines.
    /// </summary>
    public int Runs { get; private set; }

    /// <summary>
    ///  Gets whether the registers changed partway down the display.
    /// </summary>
    public bool IsSplit => Runs > 1;

    /// <summary>
    ///  Gets the registers that a run is drawn with.
    /// </summary>
    /// <param name="run">The run.</param>
    /// <returns>All of the chip's registers, as they were at the run's first line.</returns>
    public ReadOnlySpan<byte> Registers(int run) => _registers.AsSpan(run * RegisterCount, RegisterCount);

    /// <summary>
    ///  Gets a run's lines.
    /// </summary>
    /// <param name="run">The run.</param>
    /// <param name="first">The first of them in the frame.</param>
    /// <returns>The lines.</returns>
    public ReadOnlySpan<C128VdcLine> Lines(int run, out int first)
    {
        first = _firsts[run];
        return _lines.AsSpan(first..(run + 1 < Runs ? _firsts[run + 1] : Count));
    }

    /// <summary>
    ///  Starts a new frame.
    /// </summary>
    public void Clear()
    {
        Count = 0;
        Runs = 0;
    }

    /// <summary>
    ///  Starts a run at the next line, unless its registers draw as the last run's do.
    /// </summary>
    /// <param name="registers">The chip's registers.</param>
    public void AddRun(ReadOnlySpan<byte> registers)
    {
        if (Runs > 0 && DrawAlike(Registers(Runs - 1), registers)) { return; }
        if (Runs == _firsts.Length)
        {
            Array.Resize(ref _firsts, Runs * 2);
            Array.Resize(ref _registers, Runs * 2 * RegisterCount);
        }

        registers.CopyTo(_registers.AsSpan(Runs * RegisterCount));
        _firsts[Runs++] = Count;
    }

    /// <summary>
    ///  Adds a displayed line to the last run.
    /// </summary>
    /// <param name="line">The line.</param>
    public void AddLine(C128VdcLine line)
    {
        if (Count == _lines.Length) { Array.Resize(ref _lines, Count * 2); }
        _lines[Count++] = line;
    }

    // Whether the registers that a line is drawn with are the same: R1, R9 and R22 to R29, less R24's block copy bit.
    private static bool DrawAlike(ReadOnlySpan<byte> one, ReadOnlySpan<byte> other) =>
        one[1] == other[1]
            && one[9] == other[9]
            && one[22..24].SequenceEqual(other[22..24])
            && ((one[24] ^ other[24]) & 0x7F) == 0
            && one[25..30].SequenceEqual(other[25..30]);
}
