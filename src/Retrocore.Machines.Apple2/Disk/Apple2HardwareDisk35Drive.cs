// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A drive of the 3.5 controller that runs Apple's firmware (<see cref="Apple2SuperDriveCard"/>), whose disk turns under
///  its head.
/// </summary>
[Stateful]
public sealed partial class Apple2HardwareDisk35Drive : Apple2Disk35Drive
{
    [NotState("Set as the machine is built")]
    private readonly Apple2SuperDriveCard _card;

    // The disk that is in the mechanism as far as the host knows.
    [NotState("The disk, which the state keeps itself")]
    private Disk35Disk? _known;

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="card">The controller.</param>
    /// <param name="drive">One or two.</param>
    /// <param name="slot">The slot to name the drive by too, or null for none.</param>
    internal Apple2HardwareDisk35Drive(Apple2SuperDriveCard card, int drive, int? slot) : base(drive, slot) => _card = card;

    /// <inheritdoc/>
    private protected override int Slot => _card.Slot;

    private SonyDrive Mechanism => _card.GetDrive(Drive);

    /// <inheritdoc/>
    public override Disk35Disk? Disk
    {
        get
        {
            Update();
            return _known;
        }
    }

    /// <inheritdoc/>
    /// <remarks>A drive whose disk turns is being read, unless it is being written.</remarks>
    public override DeviceActivity Activity
    {
        get
        {
            SonyDrive mechanism = Mechanism;
            if (!mechanism.IsMotorOn || mechanism.Disk is null) { return DeviceActivity.Idle; }
            return mechanism.IsWriting ? DeviceActivity.Writing : DeviceActivity.Reading;
        }
    }

    /// <inheritdoc/>
    public override DiskHead Head
    {
        get
        {
            SonyDrive mechanism = Mechanism;
            return new(mechanism.IsMotorOn, mechanism.IsEnabled, mechanism.Track, mechanism.Side, Sector: null);
        }
    }

    /// <inheritdoc/>
    private protected override void Update()
    {
        if (Mechanism.Disk is not null || _known is not { } ejected) { return; }
        _known = null;
        KeepEjected(ejected);
    }

    /// <inheritdoc/>
    private protected override void Load(Disk35Disk disk)
    {
        Mechanism.Insert(disk);
        _known = disk;
    }

    /// <inheritdoc/>
    private protected override void Unload()
    {
        Mechanism.Eject();
        _known = null;
    }
}
