// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class Hdc9234FloppyDrives
{
    /// <summary>
    ///  One of the drives.
    /// </summary>
    /// <param name="drives">The drives it is one of.</param>
    /// <param name="lastCylinder">The last cylinder its heads step to.</param>
    private sealed class Mechanism(Hdc9234FloppyDrives drives, int lastCylinder) : IHdc9234Drive
    {
        private const byte DataMark = 0xFB;
        private const byte DeletedMark = 0xF8;

        /// <summary>
        ///  Gets or sets the disk in the drive, or null.
        /// </summary>
        internal FloppyDisk? Disk { get; set; }

        /// <summary>
        ///  Gets the cylinder the heads are on.
        /// </summary>
        internal int Cylinder { get; private set; }

        /// <inheritdoc/>
        public bool IsReady => true;

        /// <inheritdoc/>
        public bool IsTrackZero => Cylinder == 0;

        /// <inheritdoc/>
        public bool IsWriteProtected => Disk?.IsWriteProtected == true;

        /// <inheritdoc/>
        public bool IsSeekComplete => true;

        /// <inheritdoc/>
        public int RotationsPerMinute => 300;

        /// <inheritdoc/>
        public void Step(bool inward) => Cylinder = Math.Clamp(Cylinder + (inward ? 1 : -1), 0, lastCylinder);

        /// <inheritdoc/>
        public IReadOnlyList<Hdc9234Sector> Sectors(int head, bool singleDensity)
        {
            if (drives.ReadsSingleDensity != singleDensity)
            {
                return [];
            }

            IReadOnlyList<FloppySector> track = Track(head);
            List<Hdc9234Sector> sectors = [];
            for (int index = 0; index < track.Count; index++)
            {
                FloppySector sector = track[index];
                if (sector.DoubleDensity != singleDensity)
                {
                    int length = sector.HasData ? sector.Data.Length : 0;
                    sectors.Add(new(sector.Track, sector.Side, sector.Sector, sector.SizeCode, length)
                    {
                        Index = index,
                        HasIdError = sector.IdCrcError,
                        HasDataError = sector.CrcError,
                        IsDeleted = sector.DataAddressMark == DeletedMark
                    });
                }
            }

            return sectors;
        }

        /// <inheritdoc/>
        public ReadOnlySpan<byte> Read(int head, Hdc9234Sector sector)
        {
            IReadOnlyList<FloppySector> track = Track(head);
            return sector.Index < track.Count ? track[sector.Index].Data : [];
        }

        /// <inheritdoc/>
        public void Write(int head, Hdc9234Sector sector, ReadOnlySpan<byte> data, bool deleted)
        {
            IReadOnlyList<FloppySector> track = Track(head);

            // Another disk put in since the sector was found may have none there of its size.
            if (sector.Index < track.Count && track[sector.Index].Data.Length == data.Length)
            {
                Disk?.Write(track[sector.Index], data, deleted ? DeletedMark : DataMark);
            }
        }

        /// <inheritdoc/>
        public void Format(int head, bool singleDensity, IReadOnlyList<Hdc9234Sector> sectors, byte fill)
        {
            if (!drives.MotorOn || head > 1)
            {
                return;
            }

            // A data field that is no sector size, which the controller can be told to write, leaves nothing readable.
            Disk?.Format(
                Cylinder,
                head,
                sectors.Where(sector => sector.Length is >= 128 and <= 16384 && int.IsPow2(sector.Length)).Select(sector => new FloppySector(
                    sector.Cylinder,
                    sector.Head,
                    sector.Sector,
                    Enumerable.Repeat(fill, sector.Length).ToArray(),
                    !singleDensity,
                    sector.IsDeleted ? DeletedMark : DataMark)));
        }

        private IReadOnlyList<FloppySector> Track(int head) =>
            drives.MotorOn && head <= 1 && Disk is { } disk ? disk.Track(Cylinder, head) : [];
    }
}
