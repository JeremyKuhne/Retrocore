// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.NorthStar;

namespace Retrocore.Machines.S100;

/// <summary>
///  A Shugart SA-400 5.25-inch drive on a North Star controller.
/// </summary>
/// <remarks>
///  <para>
///   By the SA400 OEM manual (Shugart 54102-2, 1978, 1.1.1 and figure 4), selecting the drive loads its head, which can
///   read 75 ms later. A step takes 40 ms and the head 10 more to settle. The head moves at once here, and reads
///   nothing until then.
///  </para>
/// </remarks>
public sealed partial class NorthStarDrive
{
    private const int HeadLoadTicks = NorthStarController.ClockHertz / 1000 * 75;
    private const int StepTicks = NorthStarController.ClockHertz / 1000 * 50;

    private readonly INorthStarController _controller;
    private ulong _settledAt;

    /// <summary>
    ///  Builds a drive.
    /// </summary>
    /// <param name="controller">The controller it is on.</param>
    /// <param name="number">Its number, 1 to 4.</param>
    internal NorthStarDrive(INorthStarController controller, int number)
    {
        _controller = controller;
        Number = number;
        Id = $"northStar{number}";
    }

    /// <summary>
    ///  Gets the drive's number, 1 to 4, as North Star numbers them.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  Gets the track the head is on, 0 to 34.
    /// </summary>
    public int Track { get; private set; }

    /// <summary>
    ///  Gets whether the controller this drive is on reads and writes double density disks.
    /// </summary>
    public bool AllowsDoubleDensity => _controller.AllowsDoubleDensity;

    /// <summary>
    ///  Gets whether the head can read.
    /// </summary>
    /// <param name="clock">The controller's clock now.</param>
    /// <returns>True once a head load's or a step's time has passed.</returns>
    internal bool Settled(ulong clock) => clock >= _settledAt;

    /// <summary>
    ///  Loads the head, as selecting the drive does.
    /// </summary>
    /// <param name="clock">The controller's clock now.</param>
    internal void LoadHead(ulong clock) => _settledAt = Math.Max(_settledAt, clock + HeadLoadTicks);

    /// <summary>
    ///  Steps the head a track, as far as track 0 and track 34.
    /// </summary>
    /// <param name="inward">Whether to step in, toward the higher tracks.</param>
    /// <param name="clock">The controller's clock now.</param>
    internal void Step(bool inward, ulong clock)
    {
        Track = Math.Clamp(Track + (inward ? 1 : -1), 0, NorthStarDisk.Tracks - 1);
        _settledAt = Math.Max(_settledAt, clock + StepTicks);
    }
}
