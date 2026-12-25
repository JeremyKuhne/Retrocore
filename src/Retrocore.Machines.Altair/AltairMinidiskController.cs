// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The MITS 88-MDS Minidisk controller, for up to four 5.25-inch drives.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="AltairFloppyController"/> has what it shares with the 88-DCDD, whose ports it takes. A select with bit 7 low
///   enables the drive its low two bits number: its motor starts, its head loads, and once the motor is up to speed,
///   <see cref="AltairMinidiskTiming.MotorCycles"/> later, the status shows the head settled. Bit 7 turns the drive off, and
///   so does an empty drive.
///  </para>
///  <para>
///   The command's bits are 0 step in, 1 step out, 2 restart the disable timer, 4 and 5 enable and disable interrupts,
///   and 7 start a write; 3 and 6, the 88-DCDD's head unload and head current, do nothing. A step holds off head
///   movement and the head status for <see cref="AltairMinidiskTiming.StepCycles"/>, as a write does head movement until its
///   sector ends.
///  </para>
///  <para>
///   The disable timer turns the drive off when <see cref="AltairMinidiskTiming.DisableSectors"/> sectors pass with no step
///   and no restart, so software that keeps using a drive restarts it. It does not count while the motor starts.
///  </para>
///  <para>
///   All this is from MITS's <i>88-MDS Minidisk</i> manual (July 1977) and its schematics. Two things they leave open: the
///   bytes a disk gives before its motor is up to speed, taken here as none, and enabling another drive without turning
///   the first off, which the manual says not to do and is taken as turning it off and the other on.
///  </para>
/// </remarks>
public sealed class AltairMinidiskController : AltairFloppyController
{
    /// <summary>
    ///  The drives the controller can address.
    /// </summary>
    public const int MaximumDrives = 4;

    // When the enabled drive's motor is up to speed, and when its last step is over.
    private ulong _motorReadyAt;
    private ulong _stepEndsAt;

    // The sectors the disable timer has counted.
    private int _idleSectors;

    /// <summary>
    ///  Builds the controller with its drives.
    /// </summary>
    /// <param name="drives">The drives, numbered from 0; at most <see cref="MaximumDrives"/>.</param>
    /// <param name="interruptEnable">Reads the 8080's INTE, which the status register shows.</param>
    internal AltairMinidiskController(int drives, Func<bool> interruptEnable)
        : base(AltairDiskLayout.Minidisk, AltairMinidiskTiming.Controller, drives, MaximumDrives, interruptEnable)
    {
    }

    /// <inheritdoc/>
    public override string Name => "88-MDS";

    /// <inheritdoc/>
    private protected override bool Settled => Selected is not null && Cycle >= _motorReadyAt && Cycle >= _stepEndsAt;

    /// <inheritdoc/>
    private protected override bool MayStep => !Writing && Cycle >= _stepEndsAt;

    /// <inheritdoc/>
    private protected override void StartSector()
    {
        base.StartSector();
        if (Cycle >= _motorReadyAt && ++_idleSectors >= AltairMinidiskTiming.DisableSectors) { Deselect(); }
    }

    /// <inheritdoc/>
    private protected override void Select(byte value)
    {
        if ((value & 0x80) != 0)
        {
            Deselect();
            return;
        }

        int number = value & 0x03;
        AltairDiskDrive? drive = number < Drives.Count ? Drives[number] : null;
        if (drive is not null && drive == Selected) { return; }
        Deselect();
        if (drive?.Disk is null) { return; }
        Take(drive);
        _motorReadyAt = Cycle + AltairMinidiskTiming.MotorCycles;
        _stepEndsAt = Cycle;
        _idleSectors = 0;
        SetHead(down: true, _motorReadyAt);
    }

    /// <inheritdoc/>
    private protected override void Command(AltairDiskDrive drive, byte value)
    {
        if ((value & 0x03) != 0)
        {
            Step(drive, value, AltairMinidiskTiming.StepPulseCycles);
            _stepEndsAt = Cycle + AltairMinidiskTiming.StepCycles;
        }

        if ((value & 0x07) != 0) { _idleSectors = 0; }
        if ((value & 0x80) != 0) { StartWrite(); }
        CommandInterrupts(value);
    }
}
