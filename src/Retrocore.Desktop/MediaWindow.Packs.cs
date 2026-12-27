// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Libraries that are .zip files.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Extracts a library that is a .zip file to a folder of its name, which takes its place in the list.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="parent">The folder to put that folder in, or null to ask for one.</param>
    /// <returns>A task that completes once it is extracted, or is not.</returns>
    internal async Task Extract(MediaLibrary library, string? parent = null)
    {
        if (parent is null)
        {
            IReadOnlyList<IStorageFolder> picked = await StorageProvider.OpenFolderPickerAsync(new()
            {
                Title = $"Extract {library.Name} To"
            });

            if (picked.Count == 0 || picked[0].TryGetLocalPath() is not { } path) { return; }
            parent = path;
        }

        string folder = Path.Join(parent, Path.GetFileNameWithoutExtension(library.Zip));
        try
        {
            MediaLibrary extracted = await Task.Run(() => LibraryFolders.Extract(RetrocorePlaces.Current, library, folder));
            LibraryAdded?.Invoke();
            FindPlaces();
            OpenLibrary(extracted.Root);
            Notify($"{extracted.Name} is now in {extracted.Root}, where you can change it. The .zip file is still there.", "info");
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidOperationException
            or InvalidDataException
            or IOException
            or UnauthorizedAccessException)
        {
            Notify($"Could not extract {library.Name}: {exception.Message}");
        }
    }
}
