// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Perf;

/// <summary>
///  VIC memory that reads as zeros, for timing the chip without a machine.
/// </summary>
internal sealed class EmptyVicMemory : IVicMemory
{
    /// <inheritdoc/>
    public byte FetchVideo(int address) => 0;

    /// <inheritdoc/>
    public byte FetchColour(int address) => 0;
}
