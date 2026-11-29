// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A file whose disk is full: every write fails.
/// </summary>
internal sealed class FailingStream : MemoryStream
{
    /// <summary>
    ///  Gets whether the stream has been closed.
    /// </summary>
    public bool Disposed { get; private set; }

    /// <inheritdoc/>
    public override void Write(ReadOnlySpan<byte> buffer) => throw new IOException("disk full");

    /// <inheritdoc/>
    public override void Write(byte[] buffer, int offset, int count) => throw new IOException("disk full");

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        Disposed = true;
        base.Dispose(disposing);
    }
}