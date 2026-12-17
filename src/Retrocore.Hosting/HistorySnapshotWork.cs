// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  An immutable snapshot queued for a history, retained when its store write fails.
/// </summary>
/// <param name="history">The history it belongs to.</param>
/// <param name="medium">The medium it came from.</param>
/// <param name="type">The medium's type.</param>
/// <param name="snapshot">The immutable snapshot.</param>
/// <param name="why">What took it.</param>
/// <param name="facts">The version's machine, drive, label and image.</param>
/// <param name="isMedium">Whether it was taken from the medium rather than restored over its image.</param>
internal sealed class HistorySnapshotWork(
    Guid history,
    IMedium medium,
    string type,
    MediumSnapshot snapshot,
    string why,
    HistoryVersion facts,
    bool isMedium)
{
    /// <summary>
    ///  Gets the history it belongs to.
    /// </summary>
    internal Guid History { get; } = history;

    /// <summary>
    ///  Gets the medium it came from.
    /// </summary>
    internal IMedium Medium { get; } = medium;

    /// <summary>
    ///  Gets the medium's type.
    /// </summary>
    internal string Type { get; } = type;

    /// <summary>
    ///  Gets the immutable snapshot.
    /// </summary>
    internal MediumSnapshot Snapshot { get; } = snapshot;

    /// <summary>
    ///  Gets what took it.
    /// </summary>
    internal string Why { get; } = why;

    /// <summary>
    ///  Gets the version's machine, drive, label and image.
    /// </summary>
    internal HistoryVersion Facts { get; } = facts;

    /// <summary>
    ///  Gets whether it was taken from the medium.
    /// </summary>
    internal bool IsMedium { get; } = isMedium;

    /// <summary>
    ///  Gets or sets whether it is queued or being written.
    /// </summary>
    internal bool Queued { get; set; }

    /// <summary>
    ///  Gets or sets whether an earlier snapshot of this history must succeed first.
    /// </summary>
    internal bool Deferred { get; set; }

    /// <summary>
    ///  Gets or sets whether its history was cleared while it waited.
    /// </summary>
    internal bool Cancelled { get; set; }

    /// <summary>
    ///  Gets or sets why its last write failed.
    /// </summary>
    internal string? Failure { get; set; }
}
