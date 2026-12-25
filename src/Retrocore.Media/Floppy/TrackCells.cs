// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Writes a track's cells in FM and MFM, as a controller formats one: IBM's gaps, address marks, ID fields and data
///  fields.
/// </summary>
/// <remarks>
///  <para>
///   The encodings and the marks are those that <see cref="FluxDecoder"/> reads, and the gaps those of the FD179x data
///   sheet's "IBM 3740 Format" and "IBM System 34 Format". They are shorter on a fuller track (<see cref="TrackFit"/>).
///  </para>
/// </remarks>
/// <param name="mfmStep">
///  How many cells of the track one cell of MFM takes, of which the last has the transition.
/// </param>
/// <param name="fmStep">How many cells of the track one cell of FM takes: on a disk with both, twice as many.</param>
internal sealed class TrackCells(int mfmStep, int fmStep)
{
    /// <summary>
    ///  The clock of an FM ID or data mark.
    /// </summary>
    internal const byte FmMarkClock = 0xC7;

    private const byte IdMark = 0xFE;
    private const byte MfmGap = 0x4E;
    private const byte FmGap = 0xFF;

    // What comes before the first sector of a track with an index mark, in bytes: gap 4a, zeros, the mark and gap 1.
    private const int MfmLead = 80 + 12 + 4 + 50;
    private const int FmLead = 40 + 6 + 1 + 26;

    private readonly List<byte> _cells = [];
    private bool _last;

    /// <summary>
    ///  Gets the cells written, 1 for a transition.
    /// </summary>
    internal IReadOnlyList<byte> Cells => _cells;

    /// <summary>
    ///  Gets the least cells that a track of sectors takes.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="fit">The gaps between them.</param>
    /// <returns>The cells of MFM; an FM one is two of them.</returns>
    internal static int Shortest(IReadOnlyList<FloppySector> sectors, TrackFit fit)
    {
        if (sectors.Count == 0) { return 0; }
        bool doubleDensity = sectors[0].DoubleDensity;
        return Bytes(doubleDensity, TrackGaps.For(fit, doubleDensity).Lead)
            + sectors.Sum(sector => Fixed(sector, fit) + Bytes(sector.DoubleDensity, TrackGaps.For(fit, sector.DoubleDensity).Shortest));
    }

    /// <summary>
    ///  Lays a track out.
    /// </summary>
    /// <param name="sectors">Its sectors, in order from the index.</param>
    /// <param name="length">How many cells it has.</param>
    /// <param name="step">How many of them one cell of MFM takes.</param>
    /// <returns>The cells, or null when the sectors don't fit.</returns>
    internal static IReadOnlyList<byte>? Track(IReadOnlyList<FloppySector> sectors, int length, int step)
    {
        TrackFit[] fits = [.. Enum.GetValues<TrackFit>().Where(fit => Shortest(sectors, fit) * step <= length)];
        if (fits.Length == 0) { return null; }
        TrackFit fit = fits[0];
        TrackCells track = new(step, step * 2);
        bool doubleDensity = sectors.Count == 0 || sectors[0].DoubleDensity;

        // The index mark goes on a track with room for it, and then the gaps after the sectors all take the same part of
        // what they can be longer by.
        int left = (length / step) - Shortest(sectors, fit);
        int lead = Bytes(doubleDensity, TrackGaps.For(fit, doubleDensity).Lead);
        int marked = Bytes(doubleDensity, doubleDensity ? MfmLead : FmLead);
        bool isMarked = left + lead >= marked;
        if (isMarked) { left -= marked - lead; }
        int most = sectors.Sum(sector => Bytes(sector.DoubleDensity, Slack(fit, sector)));
        double part = most == 0 ? 0 : Math.Min(1, (double)left / most);

        if (!isMarked)
        {
            track.Gap(doubleDensity, TrackGaps.For(fit, doubleDensity).Lead);
        }
        else if (doubleDensity)
        {
            track.Gap(doubleDensity, 80);
            track.MfmSync(0x5224, 12);
            track.Mfm(0xFC);
            track.Gap(doubleDensity, 50);
        }
        else
        {
            track.Gap(doubleDensity, 40);
            track.Fm(new byte[6]);
            track.Fm(0xFC, 0xD7);
            track.Gap(doubleDensity, 26);
        }

        foreach (FloppySector sector in sectors)
        {
            doubleDensity = sector.DoubleDensity;
            track.Sector(sector, fit);
            track.Gap(doubleDensity, TrackGaps.For(fit, doubleDensity).Shortest + (int)(Slack(fit, sector) * part));
        }

        while (track._cells.Count < length) { track.Gap(doubleDensity, 1); }
        track._cells.RemoveRange(length, track._cells.Count - length);
        return track._cells;
    }

    /// <summary>
    ///  Writes bytes in MFM.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    internal void Mfm(params ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                bool data = ((value >> bit) & 1) != 0;
                Clock(data);
                Emit(data, mfmStep);
                _last = data;
            }
        }
    }

    /// <summary>
    ///  Writes the clock before a data bit in MFM, which there is only between two zeros.
    /// </summary>
    /// <param name="next">The data bit after it.</param>
    internal void Clock(bool next) => Emit(!_last && !next, mfmStep);

    /// <summary>
    ///  Writes bytes in FM.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    internal void Fm(ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes) { Fm(value); }
    }

    /// <summary>
    ///  Writes a byte in FM.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <param name="clock">Its clock, which only a mark's has zeros in.</param>
    internal void Fm(byte value, byte clock = 0xFF)
    {
        ushort cells = FluxDecoder.FmCells(clock, value);
        for (int bit = 15; bit >= 0; bit--) { Emit(((cells >> bit) & 1) != 0, fmStep); }
        _last = (value & 1) != 0;
    }

    // What a sector takes without the gap after it: its zeros and marks, its ID field, gap 2 and its data field.
    private static int Fixed(FloppySector sector, TrackFit fit)
    {
        TrackGaps gaps = TrackGaps.For(fit, sector.DoubleDensity);
        int marks = sector.DoubleDensity ? 8 : 2;
        return Bytes(sector.DoubleDensity, gaps.IdZeros + 6 + gaps.IdGap + gaps.DataZeros + marks + sector.Data.Length + 2);
    }

    // How much longer the gap after a sector can be than the shortest.
    private static int Slack(TrackFit fit, FloppySector sector)
    {
        TrackGaps gaps = TrackGaps.For(fit, sector.DoubleDensity);
        return gaps.Longest - gaps.Shortest;
    }

    // The cells of MFM that bytes take.
    private static int Bytes(bool doubleDensity, int count) => count * (doubleDensity ? 16 : 32);

    private void Gap(bool doubleDensity, int count)
    {
        for (int index = 0; index < count; index++)
        {
            if (doubleDensity) { Mfm(MfmGap); } else { Fm(FmGap); }
        }
    }

    // Zeros and three bytes with a clock left out: $A1 before an ID or data mark, $C2 before the index's.
    private void MfmSync(ushort cells, int zeros)
    {
        Mfm(new byte[zeros]);
        for (int count = 0; count < 3; count++)
        {
            for (int bit = 15; bit >= 0; bit--) { Emit(((cells >> bit) & 1) != 0, mfmStep); }
        }

        _last = (cells & 1) != 0;
    }

    private void Sector(FloppySector sector, TrackFit fit)
    {
        bool doubleDensity = sector.DoubleDensity;
        TrackGaps gaps = TrackGaps.For(fit, doubleDensity);
        byte[] id = [IdMark, sector.Track, sector.Side, sector.Sector, sector.SizeCode];
        ushort idCrc = FluxDecoder.Crc(doubleDensity, id);
        byte[] data = [sector.DataAddressMark, .. sector.Data];
        ushort dataCrc = FluxDecoder.Crc(doubleDensity, data);
        if (sector.CrcError) { dataCrc = (ushort)~dataCrc; }
        if (doubleDensity)
        {
            MfmSync(0x4489, gaps.IdZeros);
            Mfm([.. id, (byte)(idCrc >> 8), (byte)idCrc]);
            Gap(doubleDensity, gaps.IdGap);
            MfmSync(0x4489, gaps.DataZeros);
            Mfm([.. data, (byte)(dataCrc >> 8), (byte)dataCrc]);
            return;
        }

        Fm(new byte[gaps.IdZeros]);
        Fm(IdMark, FmMarkClock);
        Fm([.. id[1..], (byte)(idCrc >> 8), (byte)idCrc]);
        Gap(doubleDensity, gaps.IdGap);
        Fm(new byte[gaps.DataZeros]);
        Fm(sector.DataAddressMark, FmMarkClock);
        Fm([.. sector.Data, (byte)(dataCrc >> 8), (byte)dataCrc]);
    }

    private void Emit(bool transition, int step)
    {
        for (int index = 1; index < step; index++) { _cells.Add(0); }
        _cells.Add(transition ? (byte)1 : (byte)0);
    }
}
