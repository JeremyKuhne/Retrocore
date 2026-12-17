// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;

namespace Retrocore.Hosting;

/// <summary>
///  Writes an image file as a save does: atomically where the file system allows, only over the revision the user
///  authorized, through a link to its target, past brief locks, and keeping the revision it replaces as the image's
///  one backup.
/// </summary>
/// <remarks>
///  <para>
///   The image is written to <c>.name.guid.saving</c> beside it, flushed, and then replaces the image:
///   <see cref="File.Replace(string, string, string?, bool)"/> on Windows, which keeps its attributes and ACLs, and a
///   rename elsewhere. Every Retrocore host on the PC takes the image's lock in <see cref="LocalData"/> around the
///   revision check and the replace, so two hosts never interleave them; a program outside Retrocore that writes the
///   file in that instant can still be overwritten, and the backup then holds what Retrocore read.
///  </para>
/// </remarks>
internal static class ImageWriter
{
    // How long a sharing violation, as OneDrive or an antivirus program holding a new file, is retried.
    private static readonly TimeSpan s_retryFor = TimeSpan.FromSeconds(2);

    // How many links a path may go through, as the file systems' own limits are about this.
    private const int MaximumLinks = 40;

    private static readonly AsyncLocal<Action<string>?> s_outputBackupPublishing = new();
    private static readonly AsyncLocal<Action<string>?> s_outputBackupCleaning = new();

    /// <summary>
    ///  Gets or sets a test barrier before an output backup is published, with its destination path.
    /// </summary>
    internal static Action<string>? OutputBackupPublishing
    {
        get => s_outputBackupPublishing.Value;
        set => s_outputBackupPublishing.Value = value;
    }

    /// <summary>
    ///  Gets or sets a test barrier before a committed output's staging file is removed, with its path.
    /// </summary>
    internal static Action<string>? OutputBackupCleaning
    {
        get => s_outputBackupCleaning.Value;
        set => s_outputBackupCleaning.Value = value;
    }

    /// <summary>
    ///  Writes an image.
    /// </summary>
    /// <param name="path">
    ///  The image's full path; a link, to the file or to a folder on its way, is followed to its target, so every path
    ///  to one image takes the same lock and backup.
    /// </param>
    /// <param name="bytes">The image.</param>
    /// <param name="expected">
    ///  The revision the image must still be, or null for no file there, as a save to a new file does.
    /// </param>
    /// <param name="authorized">
    ///  A revision the user saw and agreed to replace, though it is not <paramref name="expected"/>, or null. Its
    ///  null SHA-256 agrees to write where there is no file, as over an image deleted since.
    /// </param>
    /// <param name="makeWritable">
    ///  Whether the user agreed to make a read-only file writable to save over it; only the revision the save may
    ///  replace is made writable.
    /// </param>
    /// <param name="exactOverwrite">
    ///  Whether an explicit overwrite must still name exactly the revision there, even when the expected revision is
    ///  no file; recordings and output use this for a destination chosen anew.
    /// </param>
    /// <param name="beforeCommit">
    ///  An optional test barrier after the temporary image is written, before the backup.
    /// </param>
    /// <param name="lockContended">An optional test barrier when another host holds the image's lock.</param>
    /// <param name="beforeReplace">
    ///  An optional test barrier after each attempt's revision check, before replacement.
    /// </param>
    /// <param name="beforeBackup">
    ///  An optional test barrier after staging's revision check, before opening the backup.
    /// </param>
    /// <returns>What came of it.</returns>
    /// <exception cref="IOException">The file could not be written for a reason no one can act on here.</exception>
    internal static ImageWrite Write(
        string path,
        byte[] bytes,
        FileRevision? expected,
        Overwrite? authorized = null,
        bool makeWritable = false,
        bool exactOverwrite = false,
        Action? beforeCommit = null,
        Action? lockContended = null,
        Action<int>? beforeReplace = null,
        Action? beforeBackup = null)
    {
        string target = Resolve(path);
        using FileStream held = Lock(target, lockContended);

        // Only over the revision expected, or the one the user agreed to replace: a file that appeared or changed
        // since either was seen is a conflict.
        FileRevision? current = FileRevision.Read(target);
        if (Refusal(target, current, expected, authorized, makeWritable, exactOverwrite) is { } refused)
        {
            return refused;
        }

        bool madeWritable = false;
        bool committed = false;
        FileAttributes attributes = current is null ? default : File.GetAttributes(target);
        if (current is not null && attributes.HasFlag(FileAttributes.ReadOnly))
        {
            File.SetAttributes(target, attributes & ~FileAttributes.ReadOnly);
            madeWritable = true;
        }

        string folder = Path.GetDirectoryName(target) ?? throw new ArgumentException($"{target} is not a file.", nameof(path));
        string temporary = Path.Join(folder, $".{Path.GetFileName(target)}.{Guid.NewGuid():N}.saving");
        string? backup = current is null ? null : LocalData.BackupFor(target);
        string? stagedBackup = null;
        string? previousBackup = null;
        bool backupPublished = false;
        try
        {
            try
            {
                using FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None);
                stream.Write(bytes);
                stream.Flush(flushToDisk: true);
            }
            catch (UnauthorizedAccessException)
            {
                return new("readOnly", current, Reason: "access");
            }

            beforeCommit?.Invoke();
            FileRevision? staged = FileRevision.Read(target);
            if (!Same(current, staged)) { return new("conflict", staged); }
            beforeBackup?.Invoke();

            // Stage the revision it replaces, but do not disturb the previous backup until the target is still the
            // revision checked. A conflict rolls back a backup published for a later failed replacement attempt.
            if (current is not null)
            {
                try
                {
                    stagedBackup = StageBackup(target, current);
                }
                catch (ImageBackupConflictException exception)
                {
                    return new("conflict", exception.Revision);
                }
            }

            FileRevision? now = FileRevision.Read(target);
            if (!Same(current, now)) { return new("conflict", now); }
            if (stagedBackup is not null && backup is not null)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
                if (File.Exists(backup))
                {
                    previousBackup = $"{backup}.{Guid.NewGuid():N}.previous";
                    File.Move(backup, previousBackup, overwrite: false);
                }

                File.Move(stagedBackup, backup, overwrite: false);
                backupPublished = true;
            }

            try
            {
                int attempt = 0;
                ImageWrite? conflict = Retry(() =>
                {
                    FileRevision? at = FileRevision.Read(target);
                    if (!Same(current, at)) { return new ImageWrite("conflict", at); }
                    beforeReplace?.Invoke(++attempt);
                    try
                    {
                        if (current is null)
                        {
                            File.Move(temporary, target, overwrite: false);
                        }
                        else if (OperatingSystem.IsWindows())
                        {
                            File.Replace(temporary, target, destinationBackupFileName: null, ignoreMetadataErrors: true);
                        }
                        else
                        {
                            File.Move(temporary, target, overwrite: true);
                        }
                    }
                    catch (IOException) when (current is null && File.Exists(target))
                    {
                        return new ImageWrite("conflict", FileRevision.Read(target));
                    }

                    return null;
                });

                if (conflict is not null) { return conflict; }
                committed = true;
            }
            catch (UnauthorizedAccessException)
            {
                return new("readOnly", current, Reason: "access");
            }

            // The revision written is the bytes committed, not a read after, which another writer may already have
            // replaced: a change made since stays a change.
            return new("written", FileRevision.Of(target, bytes), Backup: backup);
        }
        finally
        {
            File.Delete(temporary);
            if (stagedBackup is not null) { File.Delete(stagedBackup); }
            if (!committed)
            {
                if (backupPublished && backup is not null) { File.Delete(backup); }
                if (previousBackup is not null && backup is not null)
                {
                    File.Move(previousBackup, backup, overwrite: false);
                }
            }
            else if (previousBackup is not null)
            {
                File.Delete(previousBackup);
            }

            if (madeWritable && !committed && File.Exists(target)) { File.SetAttributes(target, attributes); }
        }
    }

    /// <summary>
    ///  Checks a recording destination without changing it: no file, or exactly the revision the user authorized.
    /// </summary>
    /// <param name="path">The destination.</param>
    /// <param name="authorized">The revision agreed to replace, or null for no file.</param>
    /// <param name="makeWritable">Whether a read-only file may be made writable after authorization.</param>
    /// <returns><c>written</c> when it may be written, or a conflict or read-only result.</returns>
    internal static ImageWrite Destination(string path, Overwrite? authorized, bool makeWritable = false)
    {
        string target = Resolve(path);
        using FileStream held = Lock(target);
        FileRevision? current = FileRevision.Read(target);
        return Refusal(target, current, expected: null, authorized, makeWritable, exactOverwrite: true) ?? new("written", current);
    }

    /// <summary>
    ///  Opens a printer's or serial port's destination without truncating it; the host commits it after the old
    ///  attachment is ready to let go. The image lock stays with the stream until it is detached.
    /// </summary>
    /// <param name="path">The destination.</param>
    /// <param name="authorized">The revision agreed to replace, or null for no file.</param>
    /// <param name="makeWritable">Whether a read-only file may be made writable after authorization.</param>
    /// <returns>The result, and the file when it may be written.</returns>
    internal static (ImageWrite Result, ImageOutputFile? File) OpenOutput(string path, Overwrite? authorized, bool makeWritable = false)
    {
        string target = Resolve(path);
        FileStream held = Lock(target);
        FileStream? opened = null;
        bool transferred = false;
        bool madeWritable = false;
        FileAttributes attributes = default;
        string? staged = null;
        string? previous = null;
        try
        {
            FileRevision? current = FileRevision.Read(target);
            if (Refusal(target, current, expected: null, authorized, makeWritable, exactOverwrite: true) is { } refused)
            {
                return (refused, null);
            }

            if (current is not null && (attributes = File.GetAttributes(target)).HasFlag(FileAttributes.ReadOnly))
            {
                File.SetAttributes(target, attributes & ~FileAttributes.ReadOnly);
                madeWritable = true;
            }

            try
            {
                opened = new(target, current is null ? FileMode.CreateNew : FileMode.Open, FileAccess.ReadWrite, FileShare.Read);
            }
            catch (IOException) when (current is null && File.Exists(target))
            {
                return (new("conflict", FileRevision.Read(target)), null);
            }
            catch (Exception exception) when (exception is (FileNotFoundException or DirectoryNotFoundException) && current is not null)
            {
                return (new("conflict", FileRevision.Read(target)), null);
            }

            if (current is not null && !Same(current, Revision(target, opened)))
            {
                return (new("conflict", FileRevision.Read(target)), null);
            }

            string? backup = current is null ? null : LocalData.BackupFor(target);
            if (backup is not null) { previous = PreviousBackup(backup); }
            try
            {
                if (current is not null) { staged = StageBackup(target, current, opened); }
            }
            catch (ImageBackupConflictException exception)
            {
                return (new("conflict", exception.Revision), null);
            }

            ImageOutputFile file = new(target, opened, held, current, backup, staged, previous, madeWritable ? attributes : null);
            transferred = true;
            return (new("written", current, Backup: backup), file);
        }
        finally
        {
            if (!transferred)
            {
                opened?.Dispose();
                if (staged is not null) { File.Delete(staged); }
                if (previous is not null) { File.Delete(previous); }
                if (madeWritable && File.Exists(target)) { File.SetAttributes(target, attributes); }
                held.Dispose();
            }
        }
    }

    private static ImageWrite? Refusal(
        string target,
        FileRevision? current,
        FileRevision? expected,
        Overwrite? authorized,
        bool makeWritable,
        bool exactOverwrite)
    {
        bool expectedNow = expected is null ? current is null : expected.SameAs(current);
        bool allowed = exactOverwrite && authorized is not null
            ? authorized.Sha256 == current?.Sha256
            : expectedNow || authorized is not null && authorized.Sha256 == current?.Sha256;

        if (!allowed) { return new("conflict", current); }
        if (current is not null && !makeWritable && File.GetAttributes(target).HasFlag(FileAttributes.ReadOnly))
        {
            return new("readOnly", current, Reason: "file");
        }

        return null;
    }

    private static bool Same(FileRevision? first, FileRevision? second) => first is null ? second is null : first.SameAs(second);

    private static FileRevision Revision(string path, FileStream stream)
    {
        stream.Position = 0;
        string hash = Convert.ToHexStringLower(SHA256.HashData(stream));
        stream.Position = 0;
        return new(stream.Length, File.GetLastWriteTimeUtc(path), hash);
    }

    private static string? PreviousBackup(string backup)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        if (Directory.Exists(backup))
        {
            throw new IOException($"{backup} is a folder; it cannot hold an image backup.");
        }

        if (!File.Exists(backup)) { return null; }
        string previous = $"{backup}.{Guid.NewGuid():N}.previous";
        try
        {
            Retry(() =>
            {
                using FileStream from = new(backup, FileMode.Open, FileAccess.ReadWrite, FileShare.None);
                using FileStream to = new(previous, FileMode.Create, FileAccess.Write, FileShare.None);
                from.CopyTo(to);
                to.Flush(flushToDisk: true);
            });

            return previous;
        }
        catch
        {
            File.Delete(previous);
            throw;
        }
    }

    private static string StageBackup(string target, FileRevision expected, FileStream? source = null)
    {
        string backup = LocalData.BackupFor(target);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        string temporary = $"{backup}.{Guid.NewGuid():N}.saving";
        try
        {
            Retry(() =>
            {
                FileStream? own = null;
                if (source is null)
                {
                    try
                    {
                        own = new(target, FileMode.Open, FileAccess.Read, FileShare.Read);
                    }
                    catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
                    {
                        throw new ImageBackupConflictException(FileRevision.Read(target));
                    }
                }

                FileStream from = source ?? own ?? throw new InvalidOperationException("The backup has no source.");
                using FileStream to = new(temporary, FileMode.Create, FileAccess.Write, FileShare.None);
                try
                {
                    from.Position = 0;
                    from.CopyTo(to);
                    to.Flush(flushToDisk: true);
                }
                finally
                {
                    own?.Dispose();
                    source?.Seek(0, SeekOrigin.Begin);
                }
            });

            if (!expected.SameAs(FileRevision.Read(temporary)))
            {
                FileRevision? current = FileRevision.Read(target);
                if (!expected.SameAs(current)) { throw new ImageBackupConflictException(current); }
                throw new IOException($"{target} changed while its backup was written.");
            }

            FileRevision? at = FileRevision.Read(target);
            if (!expected.SameAs(at)) { throw new ImageBackupConflictException(at); }
            return temporary;
        }
        catch
        {
            File.Delete(temporary);
            throw;
        }
        finally
        {
            source?.Seek(0, SeekOrigin.Begin);
        }
    }

    /// <summary>
    ///  Gets the file a path names, with every link on the way followed, to the file and to the folders it is in: so a
    ///  link into a repository stays a link, and two paths to one image are the same file for its lock and its backup.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="IOException">The path goes through too many links.</exception>
    internal static string Resolve(string path)
    {
        string current = Path.GetFullPath(path);
        for (int links = 0; links < MaximumLinks; links++)
        {
            string? folder = Path.GetDirectoryName(current);
            string resolved = folder is null ? current : Path.Join(ResolveFolder(folder, depth: 0), Path.GetFileName(current));
            FileInfo file = new(resolved);
            if (file.LinkTarget is null) { return resolved; }
            current = file.ResolveLinkTarget(returnFinalTarget: false)?.FullName ?? resolved;
        }

        throw new IOException($"{path} goes through more than {MaximumLinks} links.");
    }

    // A folder with every link on its way followed, from the root down.
    private static string ResolveFolder(string folder, int depth)
    {
        if (depth > MaximumLinks) { throw new IOException($"{folder} goes through more than {MaximumLinks} links."); }
        DirectoryInfo info = new(folder);
        if (info.Parent is null) { return info.FullName; }
        string resolved = Path.Join(ResolveFolder(info.Parent.FullName, depth), info.Name);
        DirectoryInfo at = new(resolved);
        return at.LinkTarget is null || at.ResolveLinkTarget(returnFinalTarget: true) is not DirectoryInfo target
            ? resolved
            : ResolveFolder(target.FullName, depth + 1);
    }

    /// <summary>
    ///  Takes a file's lock in local data, which another host may hold for a moment.
    /// </summary>
    /// <param name="image">The file's full path.</param>
    /// <param name="contended">An optional test barrier when another host holds it.</param>
    /// <returns>The lock, held until it is disposed.</returns>
    /// <exception cref="IOException">The lock was held for longer than the moment.</exception>
    internal static FileStream Lock(string image, Action? contended = null)
    {
        string lockFile = LocalData.LockFor(image);
        Directory.CreateDirectory(Path.GetDirectoryName(lockFile) ?? LocalData.Root);
        FileStream? held = null;
        Retry(() => held = new FileStream(lockFile, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None), contended);
        return held ?? throw new IOException($"The lock on {image} could not be taken.");
    }

    /// <summary>
    ///  Retries a file operation through sharing and lock violations for a moment, as files new to OneDrive or an
    ///  antivirus program are held briefly; any other failure, and one that outlasts the moment, is thrown.
    /// </summary>
    /// <param name="operation">The operation.</param>
    internal static void Retry(Action operation) => Retry(() =>
    {
        operation();
        return true;
    });

    /// <summary>
    ///  Retries a file operation through sharing and lock violations for a moment, as files new to OneDrive or an
    ///  antivirus program are held briefly.
    /// </summary>
    /// <typeparam name="T">What the operation gives.</typeparam>
    /// <param name="operation">The operation.</param>
    /// <returns>What it gave.</returns>
    /// <exception cref="IOException">It failed otherwise, or its file was held for longer than the moment.</exception>
    internal static T Retry<T>(Func<T> operation) => Retry(operation, contended: null);

    private static T Retry<T>(Func<T> operation, Action? contended)
    {
        DateTime until = DateTime.UtcNow + s_retryFor;
        while (true)
        {
            try
            {
                return operation();
            }
            catch (IOException exception) when (IsTransient(exception) && DateTime.UtcNow < until)
            {
                contended?.Invoke();
                Thread.Sleep(50);
            }
        }
    }

    // ERROR_SHARING_VIOLATION and ERROR_LOCK_VIOLATION, and their POSIX equivalent where the file is locked.
    private static bool IsTransient(IOException exception) =>
        (exception.HResult & 0xFFFF) is 32 or 33 or 11 || OperatingSystem.IsMacOS() && (exception.HResult & 0xFFFF) == 35;

}
