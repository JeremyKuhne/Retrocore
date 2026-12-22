// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  Memory of pseudo-random bytes for a VIC, the same in every run.
/// </summary>
internal sealed class PatternVicMemory : IVicMemory
{
    /// <inheritdoc/>
    public byte FetchVideo(int address) => (byte)(((uint)address * 0x9E37_79B1) >> 21);

    /// <inheritdoc/>
    public byte FetchColour(int address) => (byte)(((uint)address * 0x85EB_CA77) >> 19);
}
