// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Having an archive store its images compressed, or as they are.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Asks, then compresses an archive's images, or decompresses them, and has it store those added later so too.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="compress">Whether to compress them.</param>
    /// <returns>When it is done, or was not to be.</returns>
    internal async Task CompressLibrary(MediaLibrary library, bool compress)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        LibraryCompressed? done = null;
        await Work(async () =>
        {
            LibraryCompression compression = new(library, RetrocorePlaces.Current.LocalData);
            HashSet<string> used = InUse();
            LibraryCompressible found = await Task.Run(() => compression.Count(compress, used.Contains, _closed.Token));
            if (_overlay.Children.Count != 0) { return; }
            string verb = compress ? "Compress" : "Decompress";
            string? answer = await Dialog.Ask(_overlay, Question(library.Name, found, compress), [verb], icon: "info");
            if (answer is null) { return; }
            using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
            used = InUse();
            Task<LibraryCompressed> storing = Task.Run(() => compression.Store(
                compress,
                stop.Token,
                path => used.Contains(path) ? "It is in a drive, or has changes that are not saved." : null));

            string busy = $"{(compress ? "Compressing" : "Decompressing")} the contents of {library.Name}. A large library takes a while.";
            if (await Task.WhenAny(storing, Task.Delay(1000)) != storing)
            {
                Notification.Show(_notifications, busy, "info", [("Cancel", stop.Cancel)]);
            }

            try
            {
                done = await storing;
            }
            catch (InvalidOperationException exception)
            {
                Notify(exception.Message);
            }
            finally
            {
                Notification.Remove(_notifications, busy);
            }
        });

        if (done is null) { return; }
        foreach (MediaPane pane in (MediaPane[])[_left, _right]) { await pane.LibraryChanged(library); }
        TitlesEdited?.Invoke();
        LibrariesListed();
        string said = Said(library.Name, done, compress);
        if (done.Left.Count == 0)
        {
            Notify(said, "info");
            return;
        }

        // The menu offers only the opposite now.
        Notification.Show(_notifications, said, "warning", [("Try Again", () => _ = CompressLibrary(library, compress))]);
    }

    // Only what was found has a line.
    private static string Question(string name, LibraryCompressible found, bool compress)
    {
        string first = found.Images == 0 ? "No disks or tapes" : DisksAndTapes(found.Images);
        List<string> lines = [$"{first} will be {(compress ? "compressed as .gz files" : "decompressed")}."];
        foreach ((string format, int count) in found.Formats)
        {
            lines.Add($"{count:N0} {format} {(count == 1 ? "file is" : "files are")} already compressed.");
        }

        if (found.Kept != 0)
        {
            lines.Add($"{DisksAndTapes(found.Kept)} in use will be skipped.");
        }

        if (found.Large != 0)
        {
            lines.Add($"{DisksAndTapes(found.Large)} over 64 MB will be skipped.");
        }

        if (found.InCloud != 0)
        {
            lines.Add($"{DisksAndTapes(found.InCloud)} only in the cloud will be skipped.");
        }

        if (compress) { lines.Add("All other file types will not be compressed."); }

        return $"{(compress ? "Compress" : "Decompress")} the contents of {name}?\n\n{string.Join('\n', lines)}\n\n"
            + $"Supported disk and tape files added later will {(compress ? "be compressed when added" : "not be compressed")}.";
    }

    private static string DisksAndTapes(int count) => count == 1 ? "1 disk or tape" : $"{count:N0} disks and tapes";

    // What was done, and why an image was not.
    private static string Said(string name, LibraryCompressed done, bool compress)
    {
        string stored = done.Images == 0
            ? $"{name} stores the disks and tapes you add {(compress ? "compressed" : "as they are")} from now on."
            : $"{(compress ? "Compressed" : "Decompressed")} {DisksAndTapes(done.Images)} in {name}, from {MakePackView.Size(done.Before)} to {MakePackView.Size(done.After)}.";

        if (done.Left.Count == 0) { return stored; }
        (string image, string why) = done.Left[0];
        string rest = done.Left.Count == 1 ? "" : $", and {done.Left.Count - 1:N0} more";
        return $"{stored} Not {image}{rest}: {why}";
    }
}
