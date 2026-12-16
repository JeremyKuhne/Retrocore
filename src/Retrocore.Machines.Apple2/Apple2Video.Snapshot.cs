// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Video
{
    /// <summary>
    ///  The video's captured state, from <see cref="CaptureState"/>: what it scanned into each cell of the frame, and
    ///  the byte it last fetched for the floating bus.
    /// </summary>
    /// <param name="Main">A copy of the main memory byte scanned into each cell.</param>
    /// <param name="Auxiliary">A copy of the auxiliary memory byte scanned into each cell.</param>
    /// <param name="Switches">A copy of the soft switches each cell was scanned with.</param>
    /// <param name="Flash">A copy of the flash phase each cell was scanned in.</param>
    /// <param name="FetchCycle">The cycle the video last fetched in, if it has.</param>
    /// <param name="FetchAddress">The address it fetched then.</param>
    /// <param name="FloatingBus">The byte it fetched then.</param>
    internal readonly record struct Snapshot(
        byte[] Main,
        byte[] Auxiliary,
        Apple2Switches[] Switches,
        bool[] Flash,
        ulong? FetchCycle,
        ushort FetchAddress,
        byte FloatingBus);
}
