// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  One unit of a PerSci 270 8-inch dual diskette drive attached to a <see cref="HeliosController"/>
///  (<em>Helios II Disk Memory System Manual</em>, 730009, 2nd printing, Mar 1978, §1.4 pp. 1-2..3, §7.12 pp. 7-59..68).
/// </summary>
public sealed partial class HeliosDrive
{
    private readonly HeliosController _controller;
    private readonly HeliosCarriage _carriage;

    /// <summary>
    ///  Builds a Helios II diskette unit sharing <paramref name="carriage"/> with its paired dual-drive unit.
    /// </summary>
    /// <param name="controller">The owning Helios II controller.</param>
    /// <param name="carriage">The shared voice-coil carriage of the PerSci 270 dual drive.</param>
    /// <param name="unit">The 0-based PTDOS unit number (<c>0</c>–<c>7</c>).</param>
    internal HeliosDrive(HeliosController controller, HeliosCarriage carriage, int unit)
    {
        _controller = controller;
        _carriage = carriage;
        Unit = unit;
        Id = $"helios{unit}";
    }

    /// <summary>
    ///  Gets the 0-based PTDOS unit number (<c>0</c>, <c>1</c>, ...).
    /// </summary>
    public int Unit { get; }

    /// <summary>
    ///  Gets the physical track (<c>0</c>–<c>76</c>) of this unit's shared PerSci 270 head carriage.
    /// </summary>
    public int Track => _carriage.Track;

    /// <summary>
    ///  Gets the shared voice-coil head carriage.
    /// </summary>
    internal HeliosCarriage Carriage => _carriage;
}
