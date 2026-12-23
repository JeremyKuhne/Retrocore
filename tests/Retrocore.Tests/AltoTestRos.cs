// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  An adapter for the Orbit's tests, which keeps what comes: its status word 0 is the last command, word 1 the command's
///  complement and the others zero. It takes packets when it is told to ask for them.
/// </summary>
internal sealed class AltoTestRos : IRosAdapter
{
    /// <summary>
    ///  Gets the commands that came.
    /// </summary>
    public List<ushort> Commands { get; } = [];

    /// <summary>
    ///  Gets how many damaged commands came.
    /// </summary>
    public int Rejected { get; private set; }

    /// <summary>
    ///  Gets the packets that came.
    /// </summary>
    public List<(ulong Video, bool Last)> Packets { get; } = [];

    /// <inheritdoc/>
    public bool RequestsPacket { get; set; }

    /// <inheritdoc/>
    public void Command(ushort command) => Commands.Add(command);

    /// <inheritdoc/>
    public void RejectCommand() => Rejected++;

    /// <inheritdoc/>
    public ushort Status(int word)
    {
        ushort command = Commands.Count == 0 ? (ushort)0 : Commands[^1];
        return word switch
        {
            0 => command,
            1 => (ushort)~command,
            _ => 0,
        };
    }

    /// <inheritdoc/>
    public void Packet(ulong video, bool lastOfLine) => Packets.Add((video, lastOfLine));

    /// <inheritdoc/>
    public void Step()
    {
    }
}
