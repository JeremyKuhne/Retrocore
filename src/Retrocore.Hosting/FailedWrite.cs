// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  A failed history write, retaining the exact snapshot and version facts to retry independently of its medium.
/// </summary>
/// <param name="token">The identity of its unresolved failure.</param>
/// <param name="history">The history it belongs to.</param>
/// <param name="type">The medium type.</param>
/// <param name="medium">The medium, only while it remains alive, for kept-version bookkeeping.</param>
/// <param name="snapshot">The exact snapshot to write.</param>
/// <param name="why">Why the snapshot was taken.</param>
/// <param name="facts">The version facts captured when it was taken.</param>
/// <param name="key">The kept-version key captured when it was taken.</param>
/// <param name="isMedium">Whether a successful write describes the medium itself.</param>
/// <param name="captured">When its write was accepted, for replay ordering.</param>
/// <param name="associationOrder">The accepted image association order, or zero when it has no image.</param>
internal sealed class FailedWrite(
    long token,
    Guid history,
    string type,
    IMedium medium,
    MediumSnapshot snapshot,
    string why,
    HistoryVersion facts,
    (Guid History, long Version) key,
    bool isMedium,
    DateTime captured,
    long associationOrder = 0)
{
    /// <summary>
    ///  Gets the identity of its unresolved failure.
    /// </summary>
    internal long Token { get; } = token;

    /// <summary>
    ///  Gets the history it belongs to.
    /// </summary>
    internal Guid History { get; } = history;

    /// <summary>
    ///  Gets the medium type.
    /// </summary>
    internal string Type { get; } = type;

    /// <summary>
    ///  Gets the medium while it remains alive.
    /// </summary>
    internal WeakReference<IMedium> Medium { get; } = new(medium);

    /// <summary>
    ///  Gets the exact snapshot to write.
    /// </summary>
    internal MediumSnapshot Snapshot { get; } = snapshot;

    /// <summary>
    ///  Gets why the snapshot was taken.
    /// </summary>
    internal string Why { get; } = why;

    /// <summary>
    ///  Gets the version facts captured when it was taken.
    /// </summary>
    internal HistoryVersion Facts { get; } = facts;

    /// <summary>
    ///  Gets the kept-version key captured when it was taken.
    /// </summary>
    internal (Guid History, long Version) Key { get; } = key;

    /// <summary>
    ///  Gets whether a successful write describes the medium itself.
    /// </summary>
    internal bool IsMedium { get; } = isMedium;

    /// <summary>
    ///  Gets when its write was accepted, for replay ordering.
    /// </summary>
    internal DateTime Captured { get; set; } = captured;

    /// <summary>
    ///  Gets or sets whether capture ordering has been resolved against persisted history.
    /// </summary>
    internal bool CaptureResolved { get; set; }

    /// <summary>
    ///  Gets or sets whether this write's accepted image association was claimed.
    /// </summary>
    internal bool AssociationClaimed { get; set; }

    /// <summary>
    ///  Gets the accepted image association order, reserved before fallible history I/O.
    /// </summary>
    internal long AssociationOrder { get; set; } = associationOrder;

    /// <summary>
    ///  Whether this failed write is queued or running.
    /// </summary>
    internal int Pending = 1;
}
