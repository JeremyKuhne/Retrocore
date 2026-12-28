// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The rows dragged from a pane as files that the system's own windows and other programs take. An image's files are
///  copied to a temporary folder the first time one of those asks for them, and not for a drag between panes.
/// </summary>
internal sealed class DraggedFiles
{
    // Kept until the window closes, as what takes the files can still be reading them after the drag.
    private static readonly List<string> s_folders = [];

    private readonly IReadOnlyList<MediaItem> _items;
    private readonly IStorageProvider _storage;
    private readonly Lazy<string[]> _paths;

    private DraggedFiles(IReadOnlyList<MediaItem> items, IStorageProvider storage)
    {
        _items = items;
        _storage = storage;
        _paths = new(Copy);
    }

    /// <summary>
    ///  Adds rows to what a drag carries. Rows that are no files add nothing.
    /// </summary>
    /// <param name="data">What the drag carries.</param>
    /// <param name="items">The rows.</param>
    /// <param name="storage">Makes the files.</param>
    internal static void Add(DataTransfer data, IReadOnlyList<MediaItem> items, IStorageProvider storage)
    {
        if (items.Count == 0 || !items.All(item => item.LocalPath is not null || (item.File is not null && item.Volume is not null)))
        {
            return;
        }

        DraggedFiles files = new(items, storage);

        // An Acorn's file has another beside it, with its addresses, which is known only once it is read.
        int most = items.Count * (items.Any(item => item.File is not null) ? 2 : 1);
        for (int index = 0; index < most; index++)
        {
            int at = index;
            data.Add(DataTransferItem.Create(DataFormat.File, () => files.File(at)));
        }
    }

    /// <summary>
    ///  Deletes the copies made for drags.
    /// </summary>
    internal static void Clear()
    {
        foreach (string folder in s_folders)
        {
            try
            {
                Directory.Delete(folder, recursive: true);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // Still being read. The system clears its temporary files in time.
            }
        }

        s_folders.Clear();
    }

    private IStorageItem? File(int index)
    {
        if (index >= _paths.Value.Length) { return null; }
        string path = _paths.Value[index];
        Uri uri = new(path);

        // Local files are found at once. Nothing here can wait, as the system asks in the middle of the drag.
        if (Directory.Exists(path))
        {
            Task<IStorageFolder?> folder = _storage.TryGetFolderFromPathAsync(uri);
            return folder.IsCompletedSuccessfully ? folder.Result : null;
        }

        Task<IStorageFile?> file = _storage.TryGetFileFromPathAsync(uri);
        return file.IsCompletedSuccessfully ? file.Result : null;
    }

    private string[] Copy()
    {
        List<string> paths = [.. _items.Where(item => item.File is null).Select(item => item.LocalPath).OfType<string>()];
        if (paths.Count == _items.Count) { return [.. paths]; }
        try
        {
            string folder = Path.Join(Path.GetTempPath(), "Retrocore", "Dragged", Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(folder);
            s_folders.Add(folder);
            VolumeCopy? last = null;
            foreach (IGrouping<IMediaVolume?, MediaItem> volume in _items.GroupBy(item => item.Volume))
            {
                if (volume.Key is not { } from) { continue; }
                last = new(from, _ => NameTaken.KeepBoth, last);
                last.Files(volume.Select(item => item.File).OfType<MediaFile>(), folder);
            }

            return [.. paths, .. Directory.EnumerateFileSystemEntries(folder)];
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return [];
        }
    }
}
