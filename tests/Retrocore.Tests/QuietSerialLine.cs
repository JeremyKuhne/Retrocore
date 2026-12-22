// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A serial port that takes nothing, for a terminal whose characters a test sends itself.
/// </summary>
internal sealed class QuietSerialLine : ISerialLine
{
    /// <inheritdoc/>
    public int CyclesPerCharacter => 1;

    /// <inheritdoc/>
    public bool CanReceive => false;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <inheritdoc/>
    public void Receive(byte value)
    {
    }
}
