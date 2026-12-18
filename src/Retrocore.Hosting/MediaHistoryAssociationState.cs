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
        Owners = new Dictionary<string, (Guid History, long Order)>(0, pathComparer);
    }

    /// <summary>
    ///  Serializes order reservations and brief association publications, not their file I/O.
    /// </summary>
    internal object OrderGate { get; } = new();

    /// <summary>
    ///  Maps captured writes to the order assigned to them.
    /// </summary>
    internal Dictionary<(Guid History, string Path, DateTime Captured), long> Orders { get; } = [];

    /// <summary>
    ///  Maps image paths to the history and order that currently owns the association.
    /// </summary>
    internal Dictionary<string, (Guid History, long Order)> Owners { get; }

    /// <summary>
    ///  Maps each history to its newest accepted image association order.
    /// </summary>
    internal Dictionary<Guid, long> Latest { get; } = [];

    /// <summary>
    ///  Gets the next association order.
    /// </summary>
    internal long NextOrder { get; set; }
}
