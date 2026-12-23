// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A disk controller card for the Peripheral Expansion System built on one of Western Digital's floppy disk
///  controllers: its drives, and the chip's clock, one for every three of the processor's.
/// </summary>
public abstract class Ti99FloppyCard : Ti99DiskCard
{
    /// <summary>
    ///  The processor clocks to each of the controller's.
    /// </summary>
    public const int ProcessorClocksPerControllerClock = 3;

    /// <summary>
    ///  The controller's clock rate.
    /// </summary>
    public const int ControllerHz = 1_000_000;

    private readonly int _maximumDrives;

    // The processor clocks not yet a whole controller clock.
    private int _remainder;

    // The processor clocks the card has run ahead of the console in READY waits, which the next Advance skips.
    private long _ranAhead;
    private long _readyClocks;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <param name="controller">The controller.</param>
    /// <param name="connectedDrives">The drives connected to the card, from drive 1.</param>
    /// <param name="maximumDrives">The drives the card controls.</param>
    /// <param name="driveInfo">Gets the description of a drive, by its number from 0.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is longer than 8 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="connectedDrives"/> is not 1 to <paramref name="maximumDrives"/>.
    /// </exception>
    private protected Ti99FloppyCard(
        ReadOnlyMemory<byte> dsrRom,
        WesternDigitalFloppyDiskController controller,
        int connectedDrives,
        int maximumDrives,
        Func<int, DeviceInfo> driveInfo)
        : base(dsrRom)
    {
        _maximumDrives = maximumDrives;
        Controller = controller;
        Drives = CreateDrives(controller, connectedDrives, maximumDrives, driveInfo);
    }

    /// <inheritdoc/>
    public override IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the card's controller, whose drives are numbered from 0.
    /// </summary>
    public WesternDigitalFloppyDiskController Controller { get; }

    /// <inheritdoc/>
    public override void Insert(int drive, FloppyDisk? disk)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(drive);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(drive, _maximumDrives);
        Controller.Insert(drive, disk);
    }

    /// <inheritdoc/>
    public override void Advance(long clocks)
    {
        long skip = Math.Min(clocks, _ranAhead);
        _ranAhead -= skip;
        long total = _remainder + clocks - skip;
        _remainder = (int)(total % ProcessorClocksPerControllerClock);
        Run(total / ProcessorClocksPerControllerClock);
    }

    /// <inheritdoc/>
    public override long TakeReadyClocks()
    {
        long clocks = _readyClocks;
        _readyClocks = 0;
        return clocks;
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _remainder = 0;
        _ranAhead = 0;
        _readyClocks = 0;
    }

    /// <summary>
    ///  Runs the controller for its own clocks.
    /// </summary>
    /// <param name="ticks">The clocks.</param>
    private protected virtual void Run(long ticks) => Controller.Advance(ticks);

    /// <summary>
    ///  Holds READY low until the controller's DRQ or IRQ, or until the motors stop, running the card ahead of the
    ///  console by the clocks held.
    /// </summary>
    private protected void WaitForController()
    {
        long ticks = 0;
        while (MotorOn && !Controller.DataRequest && !Controller.InterruptRequest)
        {
            Run(1);
            ticks++;
        }

        long clocks = ticks * ProcessorClocksPerControllerClock;
        _readyClocks += clocks;
        _ranAhead += clocks;
    }
}
