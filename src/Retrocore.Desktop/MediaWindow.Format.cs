// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Asks what to format the active pane's disk as, and does it, as a change to undo until it is saved.
    /// </summary>
    /// <returns>When it is formatted, or not.</returns>
    internal async Task FormatDisk()
    {
        if (_overlay.Children.Count != 0 || IsWorking() || _active.Location is not ImageLocation on) { return; }
        if (!await LeaveEditor()) { return; }
        IReadOnlyList<NewImageKind>? kinds = null;
        string own = "";
        await Work(async () => kinds = await Task.Run(() =>
        {
            on = (ImageLocation)on.Current();
            ImageEdits.For(on.Image).CheckWritable();
            own = on.Image.Volumes is [IMediaVolume volume, ..] ? volume.Name : "";
            return ImageFormatter.Kinds(on.Image.Bytes, on.Image.Extension);
        }));

        if (kinds is null) { return; }
        string title = $"Format {on.Title}";
        if (kinds.Count == 0)
        {
            Notify($"Retrocore formats no disk of the size and format of {on.Title}.", "info");
            return;
        }

        QuickPickItem<NewImageKind>? picked = await QuickPick.Show<NewImageKind>(
            _overlay,
            [.. kinds.Select(kind => new QuickPickItem<NewImageKind> { Label = kind.System, Value = kind })],
            title,
            "Everything on the disk goes. Undo brings it back until you save");

        if (picked?.Value is not { } chosen) { return; }
        string? name = null;
        if (chosen.LongestName != 0)
        {
            string suggested = NewImage.NameProblem(chosen, own) is null ? own : "BLANK";
            name = await InputBox.Show(_overlay, title, "The volume's name.", suggested, text => NewImage.NameProblem(chosen, text));
            if (name is null) { return; }
        }

        await Work(async () =>
        {
            ImageEdit edit = await Task.Run(() =>
            {
                ImageEdit edit = ImageEdits.For(on.Image);
                edit.Apply("Format", MacScsiDriver.Complete(ImageFormatter.Format(edit.Bytes, edit.Extension, chosen, name), edit.Extension));
                return edit;
            });

            await Changed(edit.Path);
        });

        _active.FocusList();
    }
}
