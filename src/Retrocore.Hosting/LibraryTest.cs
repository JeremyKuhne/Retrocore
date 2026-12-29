// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  Tries how a release starts, with no window: the machine runs as fast as it can, on copies of the images.
/// </summary>
internal static class LibraryTest
{
    /// <summary>
    ///  The most of a machine's own time that a test runs, in seconds.
    /// </summary>
    internal const int Longest = 1800;

    /// <summary>
    ///  How long the machine runs once its script is done, in seconds of its own time, unless something else is asked for.
    /// </summary>
    internal const double After = 30;

    /// <summary>
    ///  Runs a release's machine.
    /// </summary>
    /// <param name="starting">Works out how it starts, given what gets the file to use for an image's.</param>
    /// <param name="romFolders">The folders with the user's ROM files, or null for the machine's usual ones.</param>
    /// <param name="after">How long to run once the script is done, in seconds of the machine's own time.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>How it started, and what came of it.</returns>
    /// <exception cref="ArgumentException">It cannot start.</exception>
    /// <exception cref="InvalidDataException">The library or an image cannot be understood.</exception>
    /// <exception cref="IOException">A file is gone or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal static (LibraryStart Start, HeadlessRun Run) Run(
        Func<Func<string, string>, LibraryStart> starting,
        IReadOnlyList<string>? romFolders,
        double after = After,
        CancellationToken cancellation = default)
    {
        // A machine can write a hard disk as it runs, so the test has copies.
        string copies = Directory.CreateTempSubdirectory("retrocore-library-test-").FullName;
        try
        {
            LibraryStart start = starting(original =>
            {
                string folder = Directory.CreateDirectory(Path.Join(copies, Guid.NewGuid().ToString("N"))).FullName;
                if (PackedImage.IsCompressed(original)) { return ImageCopy.To(folder, original).Path; }
                foreach (FileInfo file in KryoFluxImage.Files(original))
                {
                    string copy = file.CopyTo(Path.Join(folder, file.Name)).FullName;
                    File.SetAttributes(copy, FileAttributes.Normal);
                }

                return Path.Join(folder, Path.GetFileName(original));
            });

            if (romFolders is { Count: > 0 }) { LaunchRoms.WithFolders(start.Configuration, romFolders); }
            return (start, HeadlessRun.Run(start.Configuration, start.Script, after, Longest, cancellation));
        }
        finally
        {
            Directory.Delete(copies, recursive: true);
        }
    }
}
