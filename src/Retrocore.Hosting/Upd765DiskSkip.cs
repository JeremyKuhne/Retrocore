// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Skips for the floppy drives of a machine with an NEC µPD765: the controller leaves out the waits itself
///  (<see cref="Upd765.SkipsWaits"/>), whatever program drives it, and this says which drive it did so for.
/// </summary>
/// <remarks>
///  <para>
///   The program's own waits stay, such as the second that a BIOS gives a motor to come up to speed.
///  </para>
/// </remarks>
/// <param name="target">The machine.</param>
/// <param name="drives">Its floppy drives.</param>
internal sealed class Upd765DiskSkip(IDebugTarget target, Upd765FloppyDrives drives) : IDiskSkip
{
    // How long after a transfer another counts as the same run, in seconds.
    private const double RunSeconds = 0.5;

    private IDevice? _hurried;
    private ulong _hurriedUntil;

    /// <summary>
    ///  Gets or sets whether the controller leaves out its waits.
    /// </summary>
    internal bool IsOn
    {
        get => drives.Controller.SkipsWaits;
        set
        {
            drives.Controller.SkipsWaits = value;
            if (!value) { drives.TakeHurriedDrive(); }
        }
    }

    /// <inheritdoc/>
    public bool MaySkip => drives.HasHurriedDrive;

    /// <inheritdoc/>
    public bool TryComplete(out IDevice? device)
    {
        device = null;
        int number = drives.TakeHurriedDrive();
        if (number < 0) { return false; }
        IReadOnlyList<IDevice> devices = target.Devices.Installed;
        for (int index = 0; index < devices.Count; index++)
        {
            if (devices[index] is not FloppyDrive drive || drive.Drive != number) { continue; }

            // One report does for a run of transfers.
            ulong now = target.MachineTicks;
            if (!ReferenceEquals(_hurried, drive) || now >= _hurriedUntil) { device = drive; }
            _hurried = drive;
            _hurriedUntil = now + (ulong)(target.MachineHertz * RunSeconds);
            break;
        }

        return false;
    }

    /// <inheritdoc/>
    public bool IsPending(IDevice device) => device is FloppyDrive && drives.Controller.CanSkipWaits;
}
