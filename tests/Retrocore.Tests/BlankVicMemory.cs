// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A 6560's memory that reads 0 everywhere, for tests that need the chip but not a picture.
/// </summary>
internal sealed class BlankVicMemory : IVicMemory
{
    /// <inheritdoc/>
    public byte FetchVideo(int address) => 0;

    /// <inheritdoc/>
    public byte FetchColour(int address) => 0;
}
