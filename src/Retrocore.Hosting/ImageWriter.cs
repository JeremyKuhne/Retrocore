// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
///   rename elsewhere. Every Retrocore host on the PC takes the image's lock in <see cref="LocalData"/>, by the path
///   <see cref="Resolve"/> gives, around the revision check and the replace, so two hosts writing one path never
///   interleave them; paths to one file through different linked folders take different locks. A program outside
///   Retrocore that writes the file in that instant can still be overwritten, and the backup then holds what Retrocore
///   read.
///  </para>
/// </remarks>
internal static class ImageWriter
{
    // How long a sharing violation, as OneDrive or an antivirus program holding a new file, is retried.
    private static readonly TimeSpan s_retryFor = TimeSpan.FromSeconds(2);

    // How many links a path may go through, as the file systems' own limits are about this.
    private const int MaximumLinks = 40;

    /// <summary>
    ///  Tries whether a file can be written over, or one be made in its folder, leaving both as they were.
    /// </summary>
    /// <param name="path">The file's path, which can be a link.</param>
    /// <exception cref="IOException">It cannot, or another program has it.</exception>
    /// <exception cref="UnauthorizedAccessException">It or its folder is read-only.</exception>
    internal static void Try(string path)
    {
        string target = Resolve(path);
        if (File.Exists(target))
        {
            Retry(() => new FileStream(target, FileMode.Open, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete).Dispose());
        }

        string temporary = Path.Join(Path.GetDirectoryName(target), $".{Path.GetFileName(target)}.{Guid.NewGuid():N}.saving");
        using FileStream made = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None, 1, FileOptions.DeleteOnClose);
    }

    /// <summary>
    ///  Writes an image.
    /// </summary>
    /// <param name="path">
    ///  The image's full path; when the file is a link, it is followed to its final target, whose lock and backup
    ///  the write takes.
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
    /// <returns>What came of it.</returns>
    /// <exception cref="IOException">The file could not be written for a reason no one can act on here.</exception>
    internal static ImageWrite Write(string path, byte[] bytes, FileRevision? expected, Overwrite? authorized = null, bool makeWritable = false)
    {
        string target = Resolve(path);
        using FileStream held = Lock(target);

        // Only over the revision expected, or the one the user agreed to replace: a file that appeared or changed
        // since either was seen is a conflict.
        FileRevision? current = FileRevision.Read(target);
        bool expectedNow = expected is null ? current is null : expected.SameAs(current);
        bool revokedByAbsence = expected is null && authorized?.Sha256 is not null && current is null;
        if (revokedByAbsence || (!expectedNow && (authorized is null || authorized.Sha256 != current?.Sha256)))
        {
            return new("conflict", current);
        }

        if (current is not null && File.GetAttributes(target) is { } attributes && attributes.HasFlag(FileAttributes.ReadOnly))
        {
            if (!makeWritable) { return new("readOnly", current, Reason: "file"); }
            File.SetAttributes(target, attributes & ~FileAttributes.ReadOnly);
        }

        string folder = Path.GetDirectoryName(target) ?? throw new ArgumentException($"{target} is not a file.", nameof(path));
        string temporary = Path.Join(folder, $".{Path.GetFileName(target)}.{Guid.NewGuid():N}.saving");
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

            // The revision it replaces is kept first, so a save never claims a backup it did not make.
            string? backup = null;
            if (current is not null)
            {
                backup = LocalData.BackupFor(target);
                Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
                Retry(() => File.Copy(target, backup, overwrite: true));
            }

            try
            {
                Retry(() =>
                {
                    if (current is not null && OperatingSystem.IsWindows())
                    {
                        File.Replace(temporary, target, destinationBackupFileName: null, ignoreMetadataErrors: true);
                    }
                    else
                    {
                        File.Move(temporary, target, overwrite: current is not null);
                    }
                });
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
        }
    }

    /// <summary>
    ///  Gets the file a save writes for a path: the path itself, or, when the file is a link, the file it finally leads
    ///  to, with the folders on the way to it followed too, so a relative link is read from the folder the link is
    ///  really in. Links among the folders of a path that is not a link are left as they are.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="IOException">The path goes through too many links.</exception>
    internal static string Resolve(string path)
    {
        string full = Path.GetFullPath(path);
        return new FileInfo(full).LinkTarget is null ? full : ResolveFully(full);
    }

    /// <summary>
    ///  Gets the file a path names, with every link on the way followed, to the file and to the folders it is in: where
    ///  the file really is, as an output's one-device-per-file check and a read-only library's root need it.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="IOException">The path goes through too many links.</exception>
    internal static string ResolveFully(string path)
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
    /// <param name="wait">Whether to retry a briefly held lock rather than refusing a competing write.</param>
    /// <returns>The lock, held until it is disposed.</returns>
    /// <exception cref="IOException">The lock could not be taken.</exception>
    internal static FileStream Lock(string image, bool wait = true)
    {
        string lockFile = LocalData.LockFor(image);
        Directory.CreateDirectory(Path.GetDirectoryName(lockFile) ?? LocalData.Root);
        if (wait) { return Retry(Open); }

        try
        {
            return Open();
        }
        catch (IOException exception) when (IsTransient(exception))
        {
            throw new IOException($"{Path.GetFileName(image)} is already being written. Try recording again when the other write finishes.", exception);
        }

        FileStream Open() => new(lockFile, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
    }

    // Retries a file operation through sharing and lock violations for a moment, as files new to OneDrive or an
    // antivirus program are held briefly; any other failure, and one that outlasts the moment, is thrown.
    private static void Retry(Action operation) => Retry(() =>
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
    internal static T Retry<T>(Func<T> operation)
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
                Thread.Sleep(50);
            }
        }
    }

    /// <summary>
    ///  Gets whether a file operation failed only because another program has the file open or locked now:
    ///  ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION, or their POSIX equivalent where the file is locked.
    /// </summary>
    /// <param name="exception">What it failed with.</param>
    /// <returns>True when it can be tried again.</returns>
    internal static bool IsTransient(IOException exception) => OperatingSystem.IsWindows()
        ? (exception.HResult & 0xFFFF) is 32 or 33
        : exception.HResult == (OperatingSystem.IsMacOS() ? 35 : 11);
}
