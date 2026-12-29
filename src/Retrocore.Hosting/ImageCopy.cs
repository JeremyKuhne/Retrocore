// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  A copy of an image checked out of a library, which leaves the library's own as it is.
/// </summary>
/// <param name="Path">The copy's path.</param>
/// <param name="Files">Its files: itself, or all of a disk's tracks.</param>
/// <param name="Folder">The folder made for it alone, or null.</param>
internal sealed record ImageCopy(string Path, IReadOnlyList<string> Files, string? Folder)
{
    /// <summary>
    ///  Copies an image into a folder, under its own name, numbered when that is taken. One that is a track's stream
    ///  goes with the rest of its disk's, in a folder of their own, as their names say which track each is. One that is
    ///  compressed is unpacked.
    /// </summary>
    /// <param name="folder">The folder, which is made when it is not there.</param>
    /// <param name="image">The image's path.</param>
    /// <returns>The copy. An image marked read-only has a copy that is not.</returns>
    /// <exception cref="IOException">It cannot be copied; what was copied of it is deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static ImageCopy To(string folder, string image)
    {
        IReadOnlyList<FileInfo> files = KryoFluxImage.Files(image);
        ImageCopy made;
        if (files.Count == 1)
        {
            string path = MachineHome.FreePath(folder, System.IO.Path.GetFileName(PackedImage.PlainPath(image)));
            made = new(path, [path], Folder: null);
        }
        else
        {
            string name = System.IO.Path.GetFileName(System.IO.Path.GetDirectoryName(image)) ?? "";
            string own = MachineHome.FreePath(folder, name.Length == 0 ? "Disk" : name);
            made = new(System.IO.Path.Join(own, System.IO.Path.GetFileName(image)), [.. files.Select(file => System.IO.Path.Join(own, file.Name))], own);
        }

        Directory.CreateDirectory(made.Folder ?? folder);
        try
        {
            foreach ((FileInfo file, string copy) in files.Zip(made.Files))
            {
                PackedImage.CopyAs(file.FullName, copy);
                FileAttributes attributes = File.GetAttributes(copy);
                if (attributes.HasFlag(FileAttributes.ReadOnly))
                {
                    File.SetAttributes(copy, attributes & ~FileAttributes.ReadOnly);
                }
            }
        }
        catch (InvalidDataException exception)
        {
            made.Delete();
            throw new IOException(exception.Message, exception);
        }
        catch
        {
            made.Delete();
            throw;
        }

        return made;
    }

    /// <summary>
    ///  Deletes the copy, which nothing uses. What of it cannot be deleted is only a spare file.
    /// </summary>
    internal void Delete()
    {
        try
        {
            foreach (string file in Files) { File.Delete(file); }
            if (Folder is not null) { Directory.Delete(Folder); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
        }
    }
}
