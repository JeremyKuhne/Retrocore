// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A serial port that keeps what it receives, for tests of what sends to one.
/// </summary>
internal sealed class RecordingSerialLine : ISerialLine
{
    /// <summary>
    ///  Gets the characters received, in order.
    /// </summary>
    public List<byte> Received { get; } = [];

    /// <inheritdoc/>
    public int CyclesPerCharacter { get; set; }

    /// <inheritdoc/>
    public bool CanReceive { get; set; } = true;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <inheritdoc/>
    public void Receive(byte value) => Received.Add(value);
}
