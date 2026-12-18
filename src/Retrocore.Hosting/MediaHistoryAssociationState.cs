// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Coordinates image association writes made by separate <see cref="MediaHistory"/> instances in this process.
/// </summary>
internal sealed class MediaHistoryAssociationState
{
    /// <summary>
    ///  Initializes association state with the path comparer used by the history store.
    /// </summary>
    /// <param name="pathComparer">The path comparer for image paths.</param>
    internal MediaHistoryAssociationState(StringComparer pathComparer)
    {
        Paths = new Dictionary<string, long>(0, pathComparer);
    }

    /// <summary>
    ///  Serializes order reservations and brief association publications, not their file I/O.
    /// </summary>
    internal object OrderGate { get; } = new();

    /// <summary>
    ///  Maps image paths to their newest pending association order.
    /// </summary>
    internal Dictionary<string, long> Paths { get; }

    /// <summary>
    ///  Maps each history to its newest pending association order.
    /// </summary>
    internal Dictionary<Guid, long> Latest { get; } = [];

    /// <summary>
    ///  Gets the next association order.
    /// </summary>
    internal long NextOrder { get; set; }
}
