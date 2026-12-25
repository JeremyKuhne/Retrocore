// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's disk interface: a controller, its drives, and a ROM with Disk BASIC and MSX-DOS's routines, in a slot.
/// </summary>
public interface IMsxDiskInterface
{
    /// <summary>
    ///  Gets the drives.
    /// </summary>
    IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets whether the interface answers an address, for its ROM or a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    bool Answers(ushort address);

    /// <summary>
    ///  Reads the interface.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Read(ushort address);

    /// <summary>
    ///  Reads the interface for a debugger, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Writes one of the registers; the ROM takes no write.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void Write(ushort address, byte value);

    /// <summary>
    ///  Runs one Z80 clock.
    /// </summary>
    void Tick();

    /// <summary>
    ///  Takes the board's reset line.
    /// </summary>
    void Reset();
}
