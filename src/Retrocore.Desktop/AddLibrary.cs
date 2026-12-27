// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Asks for a folder of disks and tapes, or a .zip file of one, to list as a library, and, for one that is not a library yet, whether it is an
///  archive or shared.
/// </summary>
internal static class AddLibrary
{
    /// <summary>
    ///  Asks for the folder or the .zip file and adds it.
    /// </summary>
    /// <param name="window">The window that asks.</param>
    /// <param name="layer">Its overlay layer.</param>
    /// <param name="notify">Says how it went, with an icon.</param>
    /// <returns>The library, or null when none was added.</returns>
    internal static async Task<MediaLibrary?> Ask(TopLevel window, Panel layer, Action<string, string> notify)
    {
        if ((await QuickPick.Show(layer, Places, "Add Library", "Select what to add"))?.Value is not { } zip)
        {
            return null;
        }

        if (zip)
        {
            IReadOnlyList<IStorageFile> files = await window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
            {
                Title = "Choose a Pack",
                AllowMultiple = false,
                FileTypeFilter = [new FilePickerFileType("Packs") { Patterns = ["*.zip"] }],
            });

            return files.Count == 0 || files[0].TryGetLocalPath() is not { } file ? null : await Add(layer, file, notify);
        }

        IReadOnlyList<IStorageFolder> folders = await window.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = "Choose a Folder of Disks and Tapes",
            AllowMultiple = false,
        });

        return folders.Count == 0 || folders[0].TryGetLocalPath() is not { } folder ? null : await Add(layer, folder, notify);
    }

    /// <summary>
    ///  Adds a folder or a .zip file, asking what a folder is when it does not say.
    /// </summary>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="folder">The folder or the .zip file.</param>
    /// <param name="notify">Says how it went, with an icon.</param>
    /// <returns>The library, or null when none was added.</returns>
    internal static async Task<MediaLibrary?> Add(Panel layer, string folder, Action<string, string> notify)
    {
        bool archive = false;
        if (!LibraryFolders.IsLibrary(folder))
        {
            string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(folder));
            if ((await QuickPick.Show(layer, Kinds, $"Add {(name.Length == 0 ? folder : name)}", "Select what machines do with its disks"))?.Value is not { } picked)
            {
                return null;
            }

            archive = picked;
        }

        try
        {
            MediaLibrary added = await Task.Run(() => LibraryFolders.Add(RetrocorePlaces.Current, folder, archive));
            notify($"Added {added.Name}, {(added.Zip is not null ? "a pack" : added.Archive ? "an archive" : "a shared library")}. Insert on a drive lists its disks and tapes.", "info");
            return added;
        }
        catch (Exception exception) when (exception is InvalidOperationException or InvalidDataException or IOException or UnauthorizedAccessException)
        {
            notify($"Could not add {folder}: {exception.Message}", "error");
            return null;
        }
    }

    // What a library can be in: a .zip file or not.
    private static IReadOnlyList<QuickPickItem<bool?>> Places { get; } =
    [
        new()
        {
            Label = "Folder",
            Description = "Of disks and tapes",
            Detail = "It is used where it is.",
            Icon = "folder",
            Value = false,
        },
        new()
        {
            Label = "Pack",
            Description = "A library in a .zip file",
            Detail = "It is used where it is, and never changes.",
            Icon = "file-zip",
            Value = true,
        },
    ];

    // What a library can be. An archive is first, as it is the one that loses nothing.
    private static IReadOnlyList<QuickPickItem<bool?>> Kinds { get; } =
    [
        new()
        {
            Label = "Archive",
            Description = "Its disks never change",
            Detail = "A machine that saves one gets its own copy.",
            Icon = "archive",
            Value = true,
        },
        new()
        {
            Label = "Shared",
            Description = "Machines save to its disks",
            Detail = "Every machine that uses a disk sees what one saves on it.",
            Icon = "files",
            Value = false,
        },
    ];
}
