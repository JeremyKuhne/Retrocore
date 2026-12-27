// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  ADAMnet's line: one wire, idle high, that any node pulls low (a wired AND). Each node's 6801 transmits on P24 and
///  receives on P23, so every node, the transmitter included, reads the line as all of them drive it.
/// </summary>
public sealed class AdamNet
{
    private int _low;

    private event Action<bool>? LevelChanged;

    /// <summary>
    ///  Gets the line's level: high unless a node holds it low.
    /// </summary>
    public bool Level => _low == 0;

    /// <summary>
    ///  Connects a node's receive pin, providing the current line level and notifying it on edges.
    /// </summary>
    /// <param name="changed">Receives the level of the line.</param>
    /// <returns>Always <see langword="true"/>: ADAMnet can report all level changes.</returns>
    internal bool SubscribeSerialInput(Action<bool> changed)
    {
        LevelChanged += changed;
        changed(Level);
        return true;
    }

    /// <summary>
    ///  Sets one node's output.
    /// </summary>
    /// <param name="node">The node's bit, one per node: 1 for the master, then one for each device.</param>
    /// <param name="level">The level it drives.</param>
    internal void Drive(int node, bool level)
    {
        bool previous = Level;
        _low = level ? _low & ~node : _low | node;
        if (previous != Level) { LevelChanged?.Invoke(Level); }
    }
}
