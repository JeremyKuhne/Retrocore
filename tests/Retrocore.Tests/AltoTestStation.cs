// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  A machine's place on an <see cref="AltoTestEther"/>.
/// </summary>
/// <param name="ether">The cable.</param>
internal sealed class AltoTestStation(AltoTestEther ether) : IAltoEther
{
    /// <summary>
    ///  Gets the packets the machine has yet to take.
    /// </summary>
    public Queue<ushort[]> Waiting { get; } = [];

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<ushort> packet) => ether.Send(this, packet.ToArray());

    /// <inheritdoc/>
    public ushort[]? Receive() => Waiting.TryDequeue(out ushort[]? packet) ? packet : null;
}
