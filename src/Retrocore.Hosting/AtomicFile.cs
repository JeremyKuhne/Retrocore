// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Writes the files Retrocore keeps for the user, such as <c>locations.json</c> and machine files, and the disk images
///  the command line changes, as the machines' images are written: to a file of its own beside the file, then moved
///  over it, so a write that fails, or a PC that loses power, leaves the file as it was.
/// </summary>
internal static class AtomicFile
{
    /// <summary>
    ///  Writes text to a file atomically, making its folder when it has none.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="text">What it holds, written as UTF-8 without a byte order mark.</param>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal static void WriteAllText(string path, string text) => WriteAllBytes(path, Encoding.UTF8.GetBytes(text));

    /// <summary>
    ///  Writes bytes to a file atomically, making its folder when it has none.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="bytes">What it holds.</param>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal static void WriteAllBytes(string path, byte[] bytes)
    {
        if (Path.GetDirectoryName(Path.GetFullPath(path)) is { Length: > 0 } directory)
        {
            Directory.CreateDirectory(directory);
        }

        string temporary = $"{path}.{Environment.ProcessId}.{Guid.NewGuid():N}.saving";
        try
        {
            using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                stream.Write(bytes);
                stream.Flush(flushToDisk: true);
            }

            File.Move(temporary, path, overwrite: true);
        }
        finally
        {
            File.Delete(temporary);
        }
    }
}
