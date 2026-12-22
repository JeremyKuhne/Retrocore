// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class RetrocoreBlockController
{
    /// <summary>
    ///  The card's captured state, from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="Rom">A copy of its ROM page.</param>
    /// <param name="Error">The last command's error.</param>
    /// <param name="LastBlock">The last block read or written, or null for none.</param>
    /// <param name="LastBlockWrite">Whether that was a write.</param>
    /// <param name="Written">Whether a block has been written.</param>
    /// <param name="LastBlockCycle">The cycle of the last block read or written.</param>
    internal readonly record struct Snapshot(
        byte[] Rom,
        byte Error,
        uint? LastBlock,
        bool LastBlockWrite,
        bool Written,
        ulong LastBlockCycle);
}
