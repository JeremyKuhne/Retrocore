// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A bus that knows which addresses hold memory, for the HD6301V1's TRAP on an opcode fetched from anywhere else.
/// </summary>
internal interface IFetchCheckBus
{
    /// <summary>
    ///  Gets whether an opcode can be fetched from an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether memory, inside the chip or outside, answers there.</returns>
    bool CanFetch(ushort address);
}
