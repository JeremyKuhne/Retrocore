// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  What is at the other end of the Orbit's cable: the nine-wire interface between an image processor and a raster output
///  scanner (ROS), a laser printer's scanning head.
/// </summary>
public interface IRosAdapter
{
    /// <summary>
    ///  Gets whether the adapter asks for a packet of video.
    /// </summary>
    bool RequestsPacket { get; }

    /// <summary>
    ///  Takes a command.
    /// </summary>
    /// <param name="command">The command: its code in bits 0-3 and its argument in bits 4-15.</param>
    void Command(ushort command);

    /// <summary>
    ///  Notes a command that arrived damaged, its two copies not the same, which is ignored.
    /// </summary>
    void RejectCommand();

    /// <summary>
    ///  Gets a word of the 256 bits of status that the adapter sends over and over.
    /// </summary>
    /// <param name="word">The word, 0 to 15.</param>
    /// <returns>The word.</returns>
    ushort Status(int word);

    /// <summary>
    ///  Takes a packet of video.
    /// </summary>
    /// <param name="video">Its 64 bits, the first of them the highest.</param>
    /// <param name="lastOfLine">Whether it is the last packet of its scan-line.</param>
    void Packet(ulong video, bool lastOfLine);

    /// <summary>
    ///  Runs the adapter for a cycle of the Alto's clock.
    /// </summary>
    void Step();
}
