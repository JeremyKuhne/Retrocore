// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Atari;

/// <summary>
///  Copies the tracks of a disk image that has them, as an ATX does, to those a drive's controller reads and back. The
///  810's and 1050's data bus is inverted, so the controller's have each byte of data inverted.
/// </summary>
internal static class AtariTracks
{
    /// <summary>
    ///  Gives a drive's controller an image's tracks.
    /// </summary>
    /// <param name="tracks">The image's tracks.</param>
    /// <param name="floppy">The controller's, with nothing on them.</param>
    public static void Copy(FloppyDisk tracks, FloppyDisk floppy)
    {
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in tracks.Tracks())
        {
            foreach (FloppySector sector in sectors) { floppy.Add(cylinder, side, Invert(sector)); }
        }
    }

    /// <summary>
    ///  Gives an image each track of the controller's that differs from its own, past its write protection: what the
    ///  controller wrote before the image was protected is on the disk.
    /// </summary>
    /// <param name="floppy">The controller's tracks.</param>
    /// <param name="tracks">The image's tracks.</param>
    /// <param name="image">The image, whose protection the caller puts back.</param>
    public static void CopyBack(FloppyDisk floppy, FloppyDisk tracks, AtariDisk image)
    {
        int cylinders = Math.Max(floppy.Cylinders, tracks.Cylinders);
        for (int cylinder = 0; cylinder < cylinders && image.Tracks is not null; cylinder++)
        {
            FloppySector[] sectors = [.. floppy.Track(cylinder, 0).Select(Invert)];
            if (Same(sectors, tracks.Track(cylinder, 0))) { continue; }
            image.IsWriteProtected = false;
            image.ReplaceTrack(cylinder, sectors);
        }
    }

    private static bool Same(FloppySector[] sectors, IReadOnlyList<FloppySector> others)
    {
        if (sectors.Length != others.Count) { return false; }
        for (int index = 0; index < sectors.Length; index++)
        {
            FloppySector one = sectors[index];
            FloppySector other = others[index];
            bool same = one.Track == other.Track
                && one.Side == other.Side
                && one.Sector == other.Sector
                && one.DoubleDensity == other.DoubleDensity
                && one.DataAddressMark == other.DataAddressMark
                && one.CrcError == other.CrcError
                && one.IdCrcError == other.IdCrcError
                && one.HasData == other.HasData
                && one.WeakOffset == other.WeakOffset
                && Equals(one.Angle, other.Angle)
                && one.Data.SequenceEqual(other.Data);

            if (!same) { return false; }
        }

        return true;
    }

    private static FloppySector Invert(FloppySector sector)
    {
        byte[] data = sector.Data.ToArray();
        for (int i = 0; i < data.Length; i++) { data[i] = (byte)~data[i]; }
        return new(sector.Track, sector.Side, sector.Sector, data, sector.DoubleDensity, sector.DataAddressMark)
        {
            Angle = sector.Angle,
            CrcError = sector.CrcError,
            IdCrcError = sector.IdCrcError,
            HasData = sector.HasData,
            WeakOffset = sector.WeakOffset
        };
    }
}
