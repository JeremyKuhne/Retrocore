// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  A failed attempt to keep a rebuilt drive's previous run.
/// </summary>
/// <param name="token">The identity of its unresolved failure.</param>
/// <param name="history">The history to read.</param>
/// <param name="device">The drive whose rebuilt event is reported.</param>
/// <param name="label">The rebuilt disk's label.</param>
/// <param name="captured">When the operation was accepted.</param>
internal sealed class LastRunWrite(
    long token,
    Guid history,
    IDevice device,
    string label,
    DateTime captured)
{
    /// <summary>
    ///  Gets the identity of its unresolved failure.
    /// </summary>
    internal long Token { get; } = token;

    /// <summary>
    ///  Gets the history to read.
    /// </summary>
    internal Guid History { get; } = history;

    /// <summary>
    ///  Gets the drive while it remains alive.
    /// </summary>
    internal WeakReference<IDevice> Device { get; } = new(device);

    /// <summary>
    ///  Gets the rebuilt disk's label.
    /// </summary>
    internal string Label { get; } = label;

    /// <summary>
    ///  Gets when the operation was accepted.
    /// </summary>
    internal DateTime Captured { get; set; } = captured;

    /// <summary>
    ///  Gets or sets whether capture ordering has been resolved against persisted history.
    /// </summary>
    internal bool CaptureResolved { get; set; }

    /// <summary>
    ///  Gets or sets the exact prior-run version selected for this rebuild, once selected.
    /// </summary>
    internal string? SourceId { get; set; }

    /// <summary>
    ///  Whether the retry is queued or running.
    /// </summary>
    internal int Pending;
}
