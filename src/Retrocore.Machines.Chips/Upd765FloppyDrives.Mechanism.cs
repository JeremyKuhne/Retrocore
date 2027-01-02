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
    /// <param name="drive">Its number, from 0.</param>
    /// <param name="kind">What kind it is.</param>
    private sealed class Mechanism(Upd765FloppyDrives drives, int drive, Upd765DriveKind kind) : IUpd765Drive
    {
        // The data bytes that a turn at 300 rpm has room for in double density, at 250 kilobits a second.
        private const int DoubleDensityTurn = 6250;

        // The most cylinders that a disk of 48 tracks to an inch has.
        private const int FullPitchCylinders = 42;

        private const int HighDensity = 500_000;

        // The position the disk had when the motor last started or stopped, and when the motor started.
        private double _turned;
        private long _started;
        private bool _motor;
        private FloppyDisk? _disk;

        // Whether the disk has 48 tracks to an inch, in a drive of 96.
        private bool _isFullPitch;

        // The cylinder of the last format since the disk was put in, or -1.
        private int _formatted;

        /// <summary>
        ///  Gets or sets the disk in the drive, or null.
        /// </summary>
        internal FloppyDisk? Disk
        {
            get => _disk;
            set
            {
                _disk = value;
                _formatted = -1;
                _isFullPitch = kind.IsHalfPitch
                    && value is { Cylinders: > 0 and <= FullPitchCylinders }
                    && RateOf(value.Track(cylinder: 0, side: 0)) != HighDensity;

                IsDiskChanged = true;
            }
        }

        /// <summary>
        ///  Gets whether the door has been open since the heads last moved.
        /// </summary>
        internal bool IsDiskChanged { get; private set; } = true;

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
        public bool IsWriteProtected => Disk?.IsWriteProtected ?? kind.IsProtectedWhenEmpty;

        /// <inheritdoc/>
        public bool IsTwoSided => drives.IsTwoSideProtection ? IsWriteProtected : kind.Sides == 2;

        /// <inheritdoc/>
        public bool HasFault => false;

        /// <inheritdoc/>
        public double? Position => _motor && Disk is not null ? Turned : null;

        /// <inheritdoc/>
        public void TurnTo(double position)
        {
            if (Position is null) { return; }
            _turned = position;
            _started = drives.Controller.Time;
            drives._hurried = drive;
        }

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
        public void Step(bool inward)
        {
            Cylinder = Math.Clamp(Cylinder + (inward ? 1 : -1), 0, kind.LastCylinder);
            IsDiskChanged &= Disk is null;
        }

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
            if (head >= kind.Sides || Disk is not { } disk) { return; }
            if (kind.IsHalfPitch) { Pitch(disk, sectors); }
            _formatted = Cylinder;
            disk.Format(_isFullPitch ? Cylinder / 2 : Cylinder, head, sectors);
        }

        // A format makes the disk's pitch: the second cylinder that it goes to is two steps from the first for 48 tracks
        // to an inch, and one for 96, which is also high density's. An image has one pitch, so what a disk of 96 held
        // between the new tracks and after them goes.
        private void Pitch(FloppyDisk disk, IReadOnlyList<FloppySector> sectors)
        {
            if (RateOf(sectors) == HighDensity || (Cylinder & 1) != 0)
            {
                _isFullPitch = false;
            }
            else if (!_isFullPitch && Cylinder == 2 && _formatted == 0)
            {
                _isFullPitch = true;
                for (int cylinder = 1; cylinder < disk.Cylinders; cylinder++)
                {
                    for (int side = 0; side < disk.Sides; side++) { disk.Format(cylinder, side, []); }
                }
            }
        }

        // The heads of a drive of 96 tracks to an inch are between two of a disk of 48 at their odd steps.
        private IReadOnlyList<FloppySector> Track(int head)
        {
            if (head >= kind.Sides || Disk is not { } disk) { return []; }
            if (!_isFullPitch) { return disk.Track(Cylinder, head); }
            return (Cylinder & 1) == 0 ? disk.Track(Cylinder / 2, head) : [];
        }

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

            return kind.HasHighDensity && length > DoubleDensityTurn ? HighDensity : 250_000 * kind.RotationsPerMinute / 300;
        }
    }
}
