// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mpu401
{
    /// <summary>
    ///  Bytes that the host must send next.
    /// </summary>
    /// <param name="kind">What they are.</param>
    /// <param name="number">The command that they follow, or the track that they are for.</param>
    private sealed class Expected(ExpectedKind kind, int number)
    {
        /// <summary>
        ///  Gets what the bytes are.
        /// </summary>
        internal ExpectedKind Kind { get; } = kind;

        /// <summary>
        ///  Gets the command that they follow, or the track that they are for.
        /// </summary>
        internal int Number { get; } = number;

        /// <summary>
        ///  Gets or sets whether a track or the conductor asked for them, so that they aren't expected once playing stops.
        /// </summary>
        internal bool IsRequested { get; set; }

        /// <summary>
        ///  Gets the bytes that have come.
        /// </summary>
        internal List<byte> Bytes { get; } = [];
    }
}
