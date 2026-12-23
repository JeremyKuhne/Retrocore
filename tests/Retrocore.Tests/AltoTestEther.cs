// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  A cable between Altos in one test: each packet a station sends goes to the others' queues.
/// </summary>
internal sealed class AltoTestEther
{
    private readonly List<AltoTestStation> _stations = [];

    /// <summary>
    ///  Gets every packet that has been on the cable, a test's own included, in order.
    /// </summary>
    public List<ushort[]> Sent { get; } = [];

    /// <summary>
    ///  Connects a machine.
    /// </summary>
    /// <param name="alto">The machine, which has an Ethernet board.</param>
    public void Connect(AltoMachine alto)
    {
        AltoTestStation station = new(this);
        _stations.Add(station);
        Board(alto).Ether = station;
    }

    /// <summary>
    ///  Gets a machine's Ethernet board.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <returns>The board.</returns>
    public static AltoEthernet Board(AltoMachine alto) =>
        alto.Ethernet ?? throw new ArgumentException("The machine has no Ethernet board.", nameof(alto));

    /// <summary>
    ///  Sends a packet from no machine to every station.
    /// </summary>
    /// <param name="packet">The packet's words.</param>
    public void Send(params ushort[] packet) => Send(from: null, packet);

    /// <summary>
    ///  Sends a packet to every station but the one it comes from.
    /// </summary>
    /// <param name="from">The station it comes from, or <see langword="null"/>.</param>
    /// <param name="packet">The packet's words.</param>
    internal void Send(AltoTestStation? from, ushort[] packet)
    {
        Sent.Add(packet);
        foreach (AltoTestStation station in _stations)
        {
            if (station != from)
            {
                station.Waiting.Enqueue(packet);
            }
        }
    }
}
