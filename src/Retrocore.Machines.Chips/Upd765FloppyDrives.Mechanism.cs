// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765FloppyDrives
{
    /// <summary>
    ///  One of the drives.
    /// </summary>
    /// <param name="drives">The drives it is one of.</param>
    /// <param name="kind">What kind it is.</param>
    private sealed class Mechanism(Upd765FloppyDrives drives, Upd765DriveKind kind) : IUpd765Drive
    {
        // The data bytes that a turn at 300 rpm has room for in double density, at 250 kilobits a second.
        private const int DoubleDensityTurn = 6250;

        // The position the disk had when the motor last started or stopped, and when the motor started.
        private double _turned;
        private long _started;
        private bool _motor;

        /// <summary>
        ///  Gets or sets the disk in the drive, or null.
        /// </summary>
        internal FloppyDisk? Disk { get; set; }

        /// <summary>
        ///  Gets the cylinder the heads are on.
        /// </summary>
        internal int Cylinder { get; private set; }

        /// <summary>
        ///  Gets or sets whether the motor runs.
        /// </summary>
        internal bool Motor
        {
            get => _motor;
            set
            {
                if (value == _motor) { return; }
                if (value) { _started = drives.Controller.Time; } else { _turned = Turned; }
                _motor = value;
            }
        }

        /// <inheritdoc/>
        public bool IsTrackZero => Cylinder == 0;

        /// <inheritdoc/>
        public bool IsWriteProtected => Disk?.IsWriteProtected == true;

        /// <inheritdoc/>
        public bool IsTwoSided => kind.Sides == 2;

        /// <inheritdoc/>
        public bool HasFault => false;

        /// <inheritdoc/>
        public double? Position => _motor && Disk is not null ? Turned : null;

        private double Turned
        {
            get
            {
                if (!_motor) { return _turned; }
                double turns = _turned + ((double)(drives.Controller.Time - _started) * kind.RotationsPerMinute / (60.0 * drives._clockHertz));
                return turns - Math.Floor(turns);
            }
        }

        /// <inheritdoc/>
        public void Step(bool inward) => Cylinder = Math.Clamp(Cylinder + (inward ? 1 : -1), 0, kind.LastCylinder);

        /// <inheritdoc/>
        public IReadOnlyList<FloppySector> Sectors(int head, int dataRate)
        {
            IReadOnlyList<FloppySector> track = Track(head);
            return track.Count == 0 || RateOf(track) != dataRate ? [] : track;
        }

        /// <inheritdoc/>
        public void Write(int head, FloppySector sector, ReadOnlySpan<byte> data, byte dataAddressMark, bool crcError)
        {
            // Another disk may have been put in, or the track formatted, since the controller found the sector.
            if (Track(head).Contains(sector)) { Disk?.Write(sector, data, dataAddressMark, crcError); }
        }

        /// <inheritdoc/>
        public void Format(int head, IReadOnlyList<FloppySector> sectors)
        {
            if (head < kind.Sides) { Disk?.Format(Cylinder, head, sectors); }
        }

        private IReadOnlyList<FloppySector> Track(int head) =>
            head < kind.Sides && Disk is { } disk ? disk.Track(Cylinder, head) : [];

        // The rate the drive gives a track's bits at: 500 kilobits a second for high density, and for double density 250,
        // or more in a drive that turns the disk faster than the 300 rpm it was written at. A disk doesn't record which it
        // is, but its sectors only fit on a double-density track when it is one.
        private int RateOf(IReadOnlyList<FloppySector> track)
        {
            int length = 0;
            foreach (FloppySector sector in track)
            {
                length += sector.DoubleDensity ? sector.Data.Length : 2 * sector.Data.Length;
            }

            return length > DoubleDensityTurn ? 500_000 : 250_000 * kind.RotationsPerMinute / 300;
        }
    }
}
