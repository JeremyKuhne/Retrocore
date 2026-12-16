// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Cassette
{
    /// <summary>
    ///  The cassette interface's state, its tape and the bits recorded but not yet written.
    /// </summary>
    /// <param name="State">The signals and place on the tape.</param>
    /// <param name="Tape">The tape, which the drive's mark keeps unchanged.</param>
    /// <param name="Bits">The bits recorded but not yet written to the tape.</param>
    internal readonly record struct Snapshot(State State, CassetteImage? Tape, bool[] Bits);
}
