// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A medium whose snapshot can fail to exercise a synchronous history lookup failure.
/// </summary>
internal sealed class ThrowingMedium : IMedium
{
    /// <summary>
    ///  Gets or sets whether snapshotting fails.
    /// </summary>
    internal bool Throw { get; set; }

    /// <inheritdoc/>
    public long Version => 1;

    /// <inheritdoc/>
    public bool IsWriteProtected { get; set; }

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() =>
        Throw ? throw new IOException("lookup history failure")
            : new("test", Version, IsWriteProtected, new byte[] { 1, 2, 3 });

    /// <inheritdoc/>
    public bool IsDirty => false;

    /// <inheritdoc/>
    public void MarkSaved() { }

    /// <inheritdoc/>
    public void MarkChanged() { }
}
