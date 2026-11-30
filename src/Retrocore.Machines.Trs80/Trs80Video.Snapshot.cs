// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Video
{
    /// <summary>
    ///  The video's state and copies of its memory and the frame's scan.
    /// </summary>
    /// <param name="State">The registers and beam position.</param>
    /// <param name="Ram">The video memory.</param>
    /// <param name="Scanned">The codes the beam scanned for each row.</param>
    /// <param name="ScannedWide">Whether each row was scanned in 32-character mode.</param>
    /// <param name="SnowBytes">The snow the CPU left on each scanline's characters, or -1.</param>
    internal readonly record struct Snapshot(
        State State,
        byte[] Ram,
        byte[] Scanned,
        bool[] ScannedWide,
        short[] SnowBytes);
}
