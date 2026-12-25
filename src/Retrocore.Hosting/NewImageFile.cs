// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Writes images to new files, such as <see cref="NewImage"/> makes, for the command line and the media window.
/// </summary>
internal static class NewImageFile
{
    /// <summary>
    ///  Makes a formatted disk's image and writes it.
    /// </summary>
    /// <param name="path">The image's path, whose extension says its format.</param>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="name">The volume's name, or null for one that says nothing.</param>
    /// <param name="kilobytes">What it holds, in K, or null for the usual.</param>
    /// <param name="system">The image of a disk whose system it takes, or null for none.</param>
    /// <param name="overwrite">Whether it may replace a file, which is kept as its backup.</param>
    /// <returns>The image's bytes.</returns>
    /// <exception cref="ArgumentException">There is no such disk, or the other has no system for it.</exception>
    /// <exception cref="InvalidDataException">The other disk does not read, or is damaged.</exception>
    /// <exception cref="IOException">It cannot be written, or a file is there already.</exception>
    /// <exception cref="UnauthorizedAccessException">The folder or the other disk may not be used.</exception>
    internal static byte[] Write(string path, NewImageKind kind, string? name, int? kilobytes, string? system, bool overwrite) =>
        Save(path, () => NewImage.Create(kind, Path.GetExtension(path), name, kilobytes, system is null ? null : System(system)), overwrite);

    /// <summary>
    ///  Writes a new image, once it is known that it may be.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="make">Makes its bytes.</param>
    /// <param name="overwrite">Whether it may replace a file, which is kept as its backup.</param>
    /// <returns>The image's bytes.</returns>
    /// <exception cref="IOException">It cannot be written, or a file is there already.</exception>
    /// <exception cref="UnauthorizedAccessException">The folder may not be used.</exception>
    internal static byte[] Save(string path, Func<byte[]> make, bool overwrite)
    {
        path = Path.GetFullPath(path);
        string file = Path.GetFileName(path);
        FileRevision? there = FileRevision.Read(ImageWriter.Resolve(path));
        if (there is not null && !overwrite) { throw new IOException($"{path} already exists."); }
        if (MediaActions.IsReadOnlyImage(path) || MediaActions.IsReadOnlyImage(ImageWriter.Resolve(path)))
        {
            throw new IOException($"{file} is read-only, or would be in a library or cache that is.");
        }

        byte[] image = make();
        string outcome = ImageWriter.Write(path, image, there).Outcome;
        if (outcome != "written")
        {
            string why = outcome == "conflict" ? "changed meanwhile, so it is left as it is" : "or its folder is read-only";
            throw new IOException($"{file} {why}.");
        }

        return image;
    }

    /// <summary>
    ///  Opens the disk whose system a new one takes. Its first volume is the one that starts.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">
    ///  It does not read, or is damaged, which could be in the system.
    /// </exception>
    internal static IMediaVolume System(string path)
    {
        string file = Path.GetFileName(path);
        MediaReading reading = MediaRecognizer.Read(KryoFluxImage.ReadFile(path), Path.GetExtension(path)).FirstOrDefault(reading => reading.Volumes.Count != 0)
            ?? throw new InvalidDataException($"{file} holds no file system that Retrocore reads.");

        return reading.Notes is [string damage, ..]
            ? throw new InvalidDataException($"{file} is damaged, so its system is not copied. {damage}")
            : reading.Volumes[0];
    }
}
