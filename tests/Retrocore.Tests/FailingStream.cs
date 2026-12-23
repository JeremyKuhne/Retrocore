// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A file whose disk is full: every write fails, unless it is told not to.
/// </summary>
internal sealed class FailingStream : MemoryStream
{
    /// <summary>
    ///  Gets whether the stream has been closed.
    /// </summary>
    public bool Disposed { get; private set; }

    /// <summary>
    ///  Gets or sets whether the disk is full.
    /// </summary>
    public bool Fails { get; set; } = true;

    /// <inheritdoc/>
    public override void Write(ReadOnlySpan<byte> buffer) => Write(buffer.ToArray(), 0, buffer.Length);

    /// <inheritdoc/>
    public override void Write(byte[] buffer, int offset, int count)
    {
        if (Fails)
        {
            throw new IOException("disk full");
        }

        base.Write(buffer, offset, count);
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        Disposed = true;
        base.Dispose(disposing);
    }
}