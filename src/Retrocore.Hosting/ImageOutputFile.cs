// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An output stream that holds the destination's host lock and can restore an authorized revision if attachment
///  fails; a new file is removed if it was never attached.
/// </summary>
internal sealed class ImageOutputFile : Stream
{
    private readonly string _path;
    private readonly FileStream _file;
    private readonly FileStream _lock;
    private readonly FileRevision? _original;
    private readonly string? _backup;
    private readonly FileAttributes? _attributes;
    private bool _committed;
    private bool _kept;
    private bool _disposed;

    /// <summary>
    ///  Opens an output transaction for a destination.
    /// </summary>
    /// <param name="path">The destination.</param>
    /// <param name="file">The opened file.</param>
    /// <param name="held">The host lock to hold until detachment.</param>
    /// <param name="original">The revision it may replace, or null for a new file.</param>
    /// <param name="backup">Where that revision was kept, or null.</param>
    /// <param name="attributes">The original attributes when the file was made writable, or null.</param>
    internal ImageOutputFile(string path, FileStream file, FileStream held, FileRevision? original, string? backup, FileAttributes? attributes)
    {
        _path = path;
        _file = file;
        _lock = held;
        _original = original;
        _backup = backup;
        _attributes = attributes;
    }

    /// <inheritdoc/>
    public override bool CanRead => _file.CanRead;

    /// <inheritdoc/>
    public override bool CanSeek => _file.CanSeek;

    /// <inheritdoc/>
    public override bool CanWrite => _file.CanWrite;

    /// <inheritdoc/>
    public override long Length => _file.Length;

    /// <inheritdoc/>
    public override long Position { get => _file.Position; set => _file.Position = value; }

    /// <summary>
    ///  Truncates the authorized destination before the device starts writing to it.
    /// </summary>
    internal void Commit()
    {
        _committed = true;
        _file.SetLength(0);
        _file.Position = 0;
        _file.Flush(flushToDisk: true);
    }

    /// <summary>
    ///  Keeps the destination once the device has taken the stream.
    /// </summary>
    internal void Keep() => _kept = true;

    /// <summary>
    ///  Restores the authorized revision and attributes if a replacement failed before the device took the stream.
    /// </summary>
    internal void Abort()
    {
        try
        {
            if (!_committed || _original is null || _backup is null) { return; }
            using FileStream backup = new(_backup, FileMode.Open, FileAccess.Read, FileShare.Read);
            _file.Position = 0;
            backup.CopyTo(_file);
            _file.SetLength(_original.Length);
            _file.Flush(flushToDisk: true);
            _committed = false;
        }
        finally
        {
            RestoreAttributes();
        }
    }

    /// <inheritdoc/>
    public override void Flush() => _file.Flush();

    /// <inheritdoc/>
    public override int Read(byte[] buffer, int offset, int count) => _file.Read(buffer, offset, count);

    /// <inheritdoc/>
    public override long Seek(long offset, SeekOrigin origin) => _file.Seek(offset, origin);

    /// <inheritdoc/>
    public override void SetLength(long value) => _file.SetLength(value);

    /// <inheritdoc/>
    public override void Write(byte[] buffer, int offset, int count) => _file.Write(buffer, offset, count);

    /// <inheritdoc/>
    public override void Write(ReadOnlySpan<byte> buffer) => _file.Write(buffer);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing || _disposed) { return; }
        _disposed = true;
        try
        {
            _file.Dispose();
            if (!_kept && _original is null) { File.Delete(_path); }
            if (!_kept) { RestoreAttributes(); }
        }
        finally
        {
            _lock.Dispose();
        }
    }

    private void RestoreAttributes()
    {
        if (_attributes is { } attributes && File.Exists(_path)) { File.SetAttributes(_path, attributes); }
    }
}
