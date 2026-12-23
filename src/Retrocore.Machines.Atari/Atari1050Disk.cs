// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Atari;

/// <summary>
///  A disk image as a 1050's WD2793 sees it: 40 tracks of 18 single-density sectors, 26 enhanced-density ones or 18 of
///  256 bytes, in the order the 1050's firmware formats them, holding the inverted bytes the 810 and 1050 write.
/// </summary>
/// <remarks>
///  <para>
///   Every revision of the firmware formats a track with its odd sectors, then its even ones (its table at <c>$FA07</c>
///   in revision K). A disk of more than 720 sectors, of 128 bytes, is enhanced density, and one of 256-byte sectors is
///   the double density of other makers' drives, MFM too, which the 1050's own firmware can't read. The three boot
///   sectors, 128 bytes in an image, fill the first half of theirs. A sector past the end of a short image isn't on the
///   disk, until the disk is formatted.
///  </para>
///  <para>
///   What the controller writes goes back to the image when each of its commands ends (<see cref="Sync"/>), a track's
///   in a format, so the image is what saves. Formatting may change the disk's density: as soon as track 0 has the
///   new one's sectors, the image becomes a disk of that density. The tracks not yet formatted then have nothing the
///   drive could read, and read as zeros in the image. A short image becomes a whole one as soon as a sector past its
///   end is formatted.
///  </para>
///  <para>
///   An image that has its tracks, as an ATX does, gives them as they are, each in its own density, and takes back each
///   one the controller has written to (<see cref="AtariTracks"/>).
///  </para>
/// </remarks>
internal sealed class Atari1050Disk
{
    /// <summary>
    ///  The tracks.
    /// </summary>
    public const int Tracks = 40;

    /// <summary>
    ///  The sectors on an enhanced-density track.
    /// </summary>
    public const int EnhancedSectorsPerTrack = 26;

    private const int SectorsPerTrack = 18;

    private long _synced;

    /// <summary>
    ///  Lays out an image's sectors.
    /// </summary>
    /// <param name="image">The image.</param>
    public Atari1050Disk(AtariDisk image)
    {
        Image = image;
        Floppy = new() { IsWriteProtected = image.IsWriteProtected };
        if (image.Tracks is { } tracks)
        {
            AtariTracks.Copy(tracks, Floppy);
            _synced = Floppy.Version;
            return;
        }

        bool enhanced = image.SectorSize == 128 && image.SectorCount > Tracks * SectorsPerTrack;
        int perTrack = enhanced ? EnhancedSectorsPerTrack : SectorsPerTrack;
        byte[] data = new byte[image.SectorSize];
        for (int track = 0; track < Tracks; track++)
        {
            for (int first = 1; first <= 2; first++)
            {
                for (int sector = first; sector <= perTrack; sector += 2)
                {
                    int logical = (track * perTrack) + sector;
                    if (logical > image.SectorCount) { continue; }
                    data.AsSpan().Clear();
                    image.ReadSector(logical, data);
                    Invert(data);
                    Floppy.Add(track, 0, new((byte)track, 0, (byte)sector, data, enhanced || image.SectorSize == 256));
                }
            }
        }

        _synced = Floppy.Version;
    }

    /// <summary>
    ///  Gets the image.
    /// </summary>
    public AtariDisk Image { get; }

    /// <summary>
    ///  Gets the tracks the controller reads.
    /// </summary>
    public FloppyDisk Floppy { get; }

    /// <summary>
    ///  Copies what the controller has written back to the image, a sector at a time where it differs.
    /// </summary>
    public void Sync()
    {
        bool protect = Image.IsWriteProtected;
        if (Floppy.Version != _synced)
        {
            try
            {
                if (Image.Tracks is { } tracks)
                {
                    AtariTracks.CopyBack(Floppy, tracks, Image);
                }
                else
                {
                    CopyBack();
                }
            }
            finally
            {
                Image.IsWriteProtected = protect;
            }
        }

        _synced = Floppy.Version;
    }

    /// <summary>
    ///  Gives the tracks the image's write protection, which the host may change while the disk is in the drive.
    /// </summary>
    public void FollowProtection()
    {
        if (Floppy.IsWriteProtected != Image.IsWriteProtected) { Floppy.IsWriteProtected = Image.IsWriteProtected; }
    }

    private void CopyBack()
    {
        // Track 0 tells the density, as it does the firmware.
        IReadOnlyList<FloppySector> outside = Floppy.Track(0, 0);
        if (outside.Count == 0) { return; }
        bool doubleDensity = outside[0].DoubleDensity;
        int size = outside[0].Data.Length;
        if (size is not (128 or 256)) { return; }
        int perTrack = doubleDensity && size == 128 ? EnhancedSectorsPerTrack : SectorsPerTrack;
        bool enhanced = Image.SectorCount > Tracks * SectorsPerTrack;
        bool grown = Floppy.Tracks().Any(track => track.Sectors.Any(sector =>
            sector.Sector >= 1 && sector.Sector <= perTrack && (track.Cylinder * perTrack) + sector.Sector > Image.SectorCount));

        if (size != Image.SectorSize || (size == 128 && doubleDensity != enhanced) || grown)
        {
            Image.IsWriteProtected = false;
            Image.Format(Tracks * perTrack, size);
        }

        Span<byte> written = stackalloc byte[size];
        Span<byte> current = stackalloc byte[size];
        foreach ((int cylinder, int _, IReadOnlyList<FloppySector> track) in Floppy.Tracks())
        {
            foreach (FloppySector sector in track)
            {
                int logical = (cylinder * perTrack) + sector.Sector;
                bool ours = sector.Track == cylinder && sector.Sector >= 1 && sector.Sector <= perTrack;
                bool same = sector.DoubleDensity == doubleDensity && sector.Data.Length == size;
                if (!ours || !same || logical > Image.SectorCount) { continue; }

                sector.Data.CopyTo(written);
                Invert(written);
                int length = Image.SizeOf(logical);
                Image.ReadSector(logical, current);
                if (written[..length].SequenceEqual(current[..length])) { continue; }

                // A write the controller took is on the disk, though the image has been protected since the computer's
                // command: it still goes to the image, past the protection Sync puts back.
                Image.IsWriteProtected = false;
                Image.WriteSector(logical, written);
            }
        }
    }

    private static void Invert(Span<byte> data)
    {
        for (int i = 0; i < data.Length; i++) { data[i] = (byte)~data[i]; }
    }
}
