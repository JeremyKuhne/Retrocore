// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The whole number of units a blank medium of a chosen size holds, such as megabytes.
/// </summary>
public sealed record BlankSize
{
    /// <summary>
    ///  Gets the unit, as a person reads it, such as <c>MB</c>.
    /// </summary>
    public required string Unit { get; init; }

    /// <summary>
    ///  Gets the fewest units.
    /// </summary>
    public required int Minimum { get; init; }

    /// <summary>
    ///  Gets the most units.
    /// </summary>
    public required int Maximum { get; init; }

    /// <summary>
    ///  Gets the units offered first.
    /// </summary>
    public required int Default { get; init; }

    /// <summary>
    ///  Gets whether a size is in the range.
    /// </summary>
    /// <param name="size">The units.</param>
    /// <returns>True when it is from <see cref="Minimum"/> to <see cref="Maximum"/>.</returns>
    public bool Holds(int size) => size >= Minimum && size <= Maximum;
}
