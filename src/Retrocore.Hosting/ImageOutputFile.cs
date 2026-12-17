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
    private readonly string? _stagedBackup;
    private string? _previousBackup;
    private readonly FileAttributes? _attributes;
    private bool _committed;
    private bool _backupPublished;
    private bool _abortAttempted;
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
    /// <param name="stagedBackup">The staged revision, or null.</param>
    /// <param name="previousBackup">The older backup kept for rollback, or null.</param>
    /// <param name="attributes">The original attributes when the file was made writable, or null.</param>
    internal ImageOutputFile(
        string path,
        FileStream file,
        FileStream held,
        FileRevision? original,
        string? backup,
        string? stagedBackup,
        string? previousBackup,
        FileAttributes? attributes)
    {
        _path = path;
        _file = file;
        _lock = held;
        _original = original;
        _backup = backup;
        _stagedBackup = stagedBackup;
        _previousBackup = previousBackup;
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
    ///  Gets whether the device took the file and the switch committed.
    /// </summary>
    internal bool Kept => _kept;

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
    ///  Publishes the backup before the old attachment lets go; the older backup remains available for abort.
    /// </summary>
    internal void PublishBackup()
    {
        if (_backup is null || _stagedBackup is null || _backupPublished) { return; }
        ImageWriter.OutputBackupPublishing?.Invoke(_backup);
        string temporary = $"{_backup}.{Guid.NewGuid():N}.saving";
        try
        {
            ImageWriter.Retry(() => File.Copy(_stagedBackup, temporary, overwrite: true));
            ImageWriter.Retry(() => File.Move(temporary, _backup, overwrite: true));
            _backupPublished = true;
        }
        finally
        {
            File.Delete(temporary);
        }
    }

    /// <summary>
    ///  Keeps the destination once the device has taken the stream.
    /// </summary>
    internal void Keep()
    {
        _kept = true;
        Clean();
    }

    /// <summary>
    ///  Restores the authorized revision and attributes if a replacement failed before the device took the stream.
    /// </summary>
    internal void Abort()
    {
        _abortAttempted = true;
        try
        {
            string? backup = _stagedBackup ?? (_backupPublished ? _backup : null);
            if (!_committed || _original is null || backup is null) { return; }
            using FileStream from = new(backup, FileMode.Open, FileAccess.Read, FileShare.Read);
            _file.Position = 0;
            from.CopyTo(_file);
            _file.SetLength(_original.Length);
            _file.Flush(flushToDisk: true);
            _committed = false;
        }
        finally
        {
            try
            {
                RestoreBackup();
            }
            finally
            {
                RestoreAttributes();
            }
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
            if (!_kept && !_abortAttempted) { Abort(); }
            _file.Dispose();
            if (!_kept && _original is null) { File.Delete(_path); }
            if (!_kept) { RestoreAttributes(); }
            Clean();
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

    private void RestoreBackup()
    {
        if (!_backupPublished || _backup is null) { return; }
        if (_previousBackup is { } previous)
        {
            ImageWriter.Retry(() => File.Move(previous, _backup, overwrite: true));
            _previousBackup = null;
        }
        else
        {
            ImageWriter.Retry(() => File.Delete(_backup));
        }

        _backupPublished = false;
    }

    private void Clean()
    {
        if ((_kept || !_committed) && _stagedBackup is not null)
        {
            DeleteStaging(_stagedBackup, hook: _kept);
        }

        if ((!_backupPublished || _kept) && _previousBackup is { } previous && DeleteStaging(previous))
        {
            _previousBackup = null;
        }
    }

    private bool DeleteStaging(string path, bool hook = false)
    {
        try
        {
            if (hook) { ImageWriter.OutputBackupCleaning?.Invoke(path); }
            File.Delete(path);
            return true;
        }
        catch (Exception exception) when (_kept && exception is (IOException or UnauthorizedAccessException))
        {
            try
            {
                Console.Error.WriteLine($"Retrocore: could not remove output backup staging {path}: {exception.Message}");
            }
            catch (Exception log) when (log is IOException or UnauthorizedAccessException)
            {
                // The output already moved; even an unavailable diagnostic must not fail it.
            }

            return false;
        }
    }
}
