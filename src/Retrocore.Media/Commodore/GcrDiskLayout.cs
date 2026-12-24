// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  The layout of a 35-track disk: DOS 2's of one side or of a 1571's two, its second side's tracks 36 to 70, or DOS 1's.
/// </summary>
/// <remarks>
///  <para>
///   Track 18's sector 0 is the header and has the table of what is free, four bytes a track from <c>$04</c>. A 1571's
///   disk has <c>$80</c> in the header's byte 3, its second side's counts at <c>$DD</c> in the same sector, and that side's
///   bits, three bytes a track, in track 53's sector 0. The rest of track 53 is not used.
///  </para>
/// </remarks>
/// <param name="dos">The DOS whose sectors the tracks have.</param>
/// <param name="sides">The sides, 1 or 2.</param>
internal sealed class GcrDiskLayout(CommodoreDos dos, int sides = 1) : CommodoreLayout
{
    private const byte Dos1Mark = 1;
    private const byte Dos2Mark = (byte)'A';
    private const int BackDirectoryTrack = CbmDosDisk.DirectoryTrack + GcrLayout.Tracks;
    private const int BackCounts = 0xDD;
    private const byte DoubleSided = 0x80;

    /// <summary>
    ///  Gets the layout of DOS 2, the 4040's and the 1541's.
    /// </summary>
    internal static GcrDiskLayout Dos2 { get; } = new(CommodoreDos.Dos2);

    /// <summary>
    ///  Gets the layout of a 1571's disk of two sides.
    /// </summary>
    internal static GcrDiskLayout Drive1571 { get; } = new(CommodoreDos.Dos2, sides: 2);

    /// <summary>
    ///  Gets the layout of DOS 1, the 2040's.
    /// </summary>
    internal static GcrDiskLayout Dos1 { get; } = new(CommodoreDos.Dos1);

    /// <summary>
    ///  Gets the DOS whose sectors the tracks have.
    /// </summary>
    internal CommodoreDos Dos => dos;

    /// <summary>
    ///  Gets the sides, 1 or 2.
    /// </summary>
    internal int Sides => sides;

    /// <inheritdoc/>
    internal override int Tracks => GcrLayout.Tracks * sides;

    /// <inheritdoc/>
    internal override string System => dos == CommodoreDos.Dos1 ? "Commodore DOS 1" : "Commodore DOS 2";

    /// <inheritdoc/>
    internal override int DirectoryTrack => CbmDosDisk.DirectoryTrack;

    /// <inheritdoc/>
    internal override byte Mark => dos == CommodoreDos.Dos1 ? Dos1Mark : Dos2Mark;

    /// <inheritdoc/>
    internal override int NameOffset => 0x90;

    /// <inheritdoc/>
    internal override int DirectoryInterleave => 3;

    /// <inheritdoc/>
    internal override int MapBytes => 3;

    /// <inheritdoc/>
    internal override bool HasRelative => dos != CommodoreDos.Dos1;

    /// <inheritdoc/>
    internal override bool HasLocks => dos != CommodoreDos.Dos1;

    /// <inheritdoc/>
    internal override int SectorsOn(int track) => GcrLayout.SectorsOn(OnSide(track), dos);

    /// <inheritdoc/>
    internal override int IndexOf(int track, int sector) =>
        ((track - 1) / GcrLayout.Tracks * GcrLayout.SectorCount(dos)) + GcrLayout.FirstSector(OnSide(track), dos) + sector;

    /// <inheritdoc/>
    internal override int FileInterleave(int tracks) => tracks > GcrLayout.Tracks ? 6 : 10;

    /// <inheritdoc/>
    internal override int LastTrack(ReadOnlySpan<byte> sectors) =>
        sides == 2 && (sectors[OffsetOf(DirectoryTrack, 0) + 3] & DoubleSided) != 0 ? Tracks : GcrLayout.Tracks;

    /// <inheritdoc/>
    internal override bool IsReserved(int track) => track is CbmDosDisk.DirectoryTrack or BackDirectoryTrack;

    /// <inheritdoc/>
    internal override (int Count, int Bits) MapOf(int track)
    {
        int header = OffsetOf(DirectoryTrack, 0);
        int back = track - GcrLayout.Tracks - 1;
        return back < 0
            ? (header + (4 * track), header + (4 * track) + 1)
            : (header + BackCounts + back, OffsetOf(BackDirectoryTrack, 0) + (3 * back));
    }

    /// <inheritdoc/>
    internal override IReadOnlyList<int> SystemSectors(ReadOnlySpan<byte> sectors) => LastTrack(sectors) > GcrLayout.Tracks
        ? [IndexOf(DirectoryTrack, 0), IndexOf(BackDirectoryTrack, 0)]
        : [IndexOf(DirectoryTrack, 0)];

    /// <inheritdoc/>
    internal override void Format(Span<byte> sectors, ReadOnlySpan<byte> id)
    {
        Span<byte> header = sectors.Slice(OffsetOf(DirectoryTrack, 0), SectorSize);
        header[0] = CbmDosDisk.DirectoryTrack;
        header[1] = 1;
        header[2] = Mark;
        header[3] = sides == 2 ? DoubleSided : (byte)0;
        header.Slice(NameOffset, 0x1B).Fill(CbmDosDisk.Padding);

        // DOS 1 has two spaces where the later ones have their version.
        ReadOnlySpan<byte> version = dos == CommodoreDos.Dos1
            ? [(byte)' ', (byte)' ', CbmDosDisk.Padding]
            : [CbmDosDisk.Padding, (byte)'2', (byte)'A'];

        version.CopyTo(header[0xA4..]);
    }

    /// <inheritdoc/>
    internal override bool HasHeader(ReadOnlySpan<byte> sectors) => DosOf(sectors) == dos;

    /// <summary>
    ///  Gets the DOS that a disk's header names, or null when track 18 has none that is known.
    /// </summary>
    /// <param name="sectors">The disk's sectors in order. The header's place is the same for each DOS.</param>
    /// <returns>The DOS.</returns>
    internal static CommodoreDos? DosOf(ReadOnlySpan<byte> sectors)
    {
        ReadOnlySpan<byte> header = sectors[(CbmDosDisk.IndexOf(CbmDosDisk.DirectoryTrack, 0) * SectorSize)..];
        return (header[0], header[2]) switch
        {
            (CbmDosDisk.DirectoryTrack, Dos2Mark) => CommodoreDos.Dos2,
            (CbmDosDisk.DirectoryTrack, Dos1Mark) => CommodoreDos.Dos1,
            _ => null
        };
    }

    private static int OnSide(int track) => ((track - 1) % GcrLayout.Tracks) + 1;
}
