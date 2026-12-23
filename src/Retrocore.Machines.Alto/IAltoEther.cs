// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The cable an Alto's Ethernet board is connected to: it carries whole packets, without their checksum word, which
///  each board makes and checks for itself.
/// </summary>
public interface IAltoEther
{
    /// <summary>
    ///  Sends a packet the board has transmitted to the other stations.
    /// </summary>
    /// <param name="packet">
    ///  The packet's words; the first has the destination in its left byte and the source in its right one.
    /// </param>
    void Send(ReadOnlySpan<ushort> packet);

    /// <summary>
    ///  Takes the next packet another station has sent.
    /// </summary>
    /// <returns>The packet's words, or <see langword="null"/> when there is none.</returns>
    ushort[]? Receive();
}
