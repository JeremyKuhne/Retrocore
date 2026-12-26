// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  A computer's memory as a <see cref="CommodoreRamExpansion"/> reaches it through the expansion port, in place of the
///  processor.
/// </summary>
internal interface IRamExpansionBus
{
    /// <summary>
    ///  Reads the memory map as it is now, with a read's side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte ReadForDma(ushort address);

    /// <summary>
    ///  Writes the memory map as it is now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void WriteForDma(ushort address, byte value);
}
