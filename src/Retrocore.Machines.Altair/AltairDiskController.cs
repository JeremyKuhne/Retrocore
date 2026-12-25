// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The MITS 88-DCDD floppy controller, for Pertec FD-400 8-inch drives.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="AltairFloppyController"/> has what it shares with the 88-MDS. Bit 7 of a select deselects, and its low
///   four bits otherwise number the drive. The command's bits are 0 step in, 1 step out, 2 load the head, 3 unload it, 4
///   and 5 enable and disable interrupts, 6 lower the head current, and 7 start a write. The FD-400 turns its disk
///   whenever it has power.
///  </para>
///  <para>
///   The drive's trim erase goes on for <see cref="AltairDiskTiming.TrimEraseCycles"/> after a write, holding off head
///   movement and keeping the head loaded.
///  </para>
///  <para>
///   Selecting another drive without deselecting first only disables the controller. The new address makes the old
///   drive let go of the bus's drive power line, and that clears the board's enable flip-flop, which the select has
///   no time left to set again. MITS's software deselects first.
///  </para>
///  <para>
///   All this is from the schematics of the controller's boards 1 and 2 in MITS's <i>Altair Floppy Disk
///   Documentation</i> and the I/O information there (pp. 133-136).
///  </para>
/// </remarks>
public sealed class AltairDiskController : AltairFloppyController
{
    /// <summary>
    ///  The drives the controller can address.
    /// </summary>
    public const int MaximumDrives = 16;

    // Cycles after a step: the end of the window for another, and of the settling after it.
    private const int StepWindowEnd = AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles;
    private const int StepSettled = StepWindowEnd + AltairDiskTiming.SettleStepCycles;

    // The head load flip-flop, which the status shows once the head has settled, and whether the drive's head is down,
    // as it also is through a write and its trim erase.
    private bool _headLoad;
    private ulong _settledAt;

    // The last step, and until when an earlier step's settling still holds off head movement.
    private bool _stepped;
    private ulong _stepAt;
    private ulong _settlingUntil;

    // The drive's trim erase after a write, and when it ends.
    private bool _trimErase;
    private ulong _trimEndsAt;

    /// <summary>
    ///  Builds the controller with its drives.
    /// </summary>
    /// <param name="drives">The drives, numbered from 0; at most <see cref="MaximumDrives"/>.</param>
    /// <param name="interruptEnable">Reads the 8080's INTE, which the status register shows.</param>
    internal AltairDiskController(int drives, Func<bool> interruptEnable)
        : base(AltairDiskLayout.EightInch, AltairDiskTiming.Controller, drives, MaximumDrives, interruptEnable)
    {
    }

    /// <inheritdoc/>
    public override string Name => "88-DCDD";

    /// <inheritdoc/>
    private protected override bool Settled => _headLoad && Cycle >= _settledAt;

    /// <inheritdoc/>
    private protected override bool MayStep
    {
        get
        {
            if (Writing || _trimErase || Cycle < _settlingUntil) { return false; }
            if (!_stepped) { return true; }
            ulong since = Cycle - _stepAt;
            return since is >= AltairDiskTiming.StepCycles and < StepWindowEnd or >= StepSettled;
        }
    }

    /// <inheritdoc/>
    private protected override void Advance()
    {
        if (_trimErase && Cycle >= _trimEndsAt)
        {
            // A write begun meanwhile carries the trim erase on, to its own end.
            _trimErase = Writing;
            _trimEndsAt = ulong.MaxValue;
            UpdateHead();
        }

        base.Advance();
        if (_trimErase) { NextEvent = Math.Min(NextEvent, _trimEndsAt); }
    }

    /// <inheritdoc/>
    private protected override void Select(byte value)
    {
        if ((value & 0x80) != 0)
        {
            Deselect();
            return;
        }

        int number = value & 0x0F;
        AltairDiskDrive? drive = number < Drives.Count ? Drives[number] : null;
        if (drive == Selected && drive is not null) { return; }
        bool selected = Selected is not null;
        Deselect();

        // A drive selected in another's place finds the controller disabled by the other's letting go.
        if (!selected && drive?.Disk is not null) { Take(drive); }
    }

    /// <inheritdoc/>
    private protected override void Deselect()
    {
        base.Deselect();
        _headLoad = false;
        _trimErase = false;
    }

    /// <inheritdoc/>
    private protected override void Command(AltairDiskDrive drive, byte value)
    {
        if ((value & 0x03) != 0)
        {
            // A step that cannot move the head still starts the step and settle times.
            Step(drive, value, AltairDiskTiming.StepCycles);
            StartStep();
        }

        if ((value & 0x04) != 0)
        {
            _headLoad = true;
            StartSettling();
        }
        else if ((value & 0x08) != 0)
        {
            // The status shows the head unloaded at once, though a write and its trim erase keep it down until they end.
            _headLoad = false;
        }

        if ((value & 0x80) != 0) { StartWrite(); }
        UpdateHead();
        CommandInterrupts(value);
    }

    /// <inheritdoc/>
    private protected override void WriteEnded(ulong cycles)
    {
        if (_trimErase || cycles >= AltairDiskTiming.TrimEraseStartCycles)
        {
            _trimErase = true;
            _trimEndsAt = Cycle + AltairDiskTiming.TrimEraseCycles;
        }

        UpdateHead();
    }

    // Loads or unloads the drive's head, as the head load flip-flop, a write or its trim erase asks.
    private void UpdateHead() => SetHead(Selected is not null && (_headLoad || Writing || _trimErase), Cycle);

    // Whether the last step's first hold-off is running.
    private bool Stepping => _stepped && Cycle - _stepAt < AltairDiskTiming.StepCycles;

    private void StartStep()
    {
        StartSettling();
        if (_stepped && Cycle - _stepAt >= StepWindowEnd) { _settlingUntil = _stepAt + StepSettled; }
        _stepped = true;
        _stepAt = Cycle;
    }

    // A step or a head load starts the settle time, but one during a step's first hold-off does not start it again, as
    // the same line triggers it.
    private void StartSettling()
    {
        if (!Stepping) { _settledAt = Cycle + AltairDiskTiming.HeadLoadCycles; }
    }
}
