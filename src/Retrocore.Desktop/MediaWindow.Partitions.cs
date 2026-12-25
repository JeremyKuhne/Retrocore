// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    private const string LeastDisk = "A hard disk has 1 MB or more.";

    // The image whose partitions are shown, as it was read last.
    private MediaImage? _partitioned;

    /// <summary>
    ///  Gets the list of a hard disk's partitions while it is open, for the tour.
    /// </summary>
    internal PartitionsView? Partitions { get; private set; }

    /// <summary>
    ///  Lists the partitions of the active pane's hard disk, and makes the changes asked for, each a step to undo until
    ///  it is saved. A blank disk gets a table first.
    /// </summary>
    /// <returns>When the list is closed.</returns>
    internal async Task ShowPartitions()
    {
        if (_overlay.Children.Count != 0 || IsWorking() || _active.Location is not ImageLocation on) { return; }
        if (!await LeaveEditor()) { return; }
        PartitionedDisk? disk = null;
        bool isRead = false;
        await Work(async () =>
        {
            (_partitioned, disk) = await Task.Run(() => ReadPartitions(on.Image));
            isRead = true;
        });

        if (!isRead) { return; }
        if (disk is null)
        {
            await MakeTable(on.Title);
            await Work(async () => (_partitioned, disk) = await Task.Run(() => ReadPartitions(_partitioned ?? on.Image)));
        }

        if (disk is not null) { await ShowPartitions(disk); }

        // A change makes the rows anew, so the one that had the keyboard before the list is gone.
        _partitioned = null;
        _active.FocusList();
    }

    /// <summary>
    ///  Gets whether a disk has partitions, or is a blank one that can have them.
    /// </summary>
    /// <param name="image">The disk's image.</param>
    /// <returns>Whether it is.</returns>
    private static bool TakesPartitions(MediaImage image)
    {
        const int LeastBytes = 1024 * 1024;

        // A blank disk's first blocks have one byte throughout. A 2MG's header is before them.
        const int Header = 64;
        const int Looked = 64 * PartitionedDisk.BlockSize;
        return image.Readings.Any(reading => reading.Partitions is not null)
            || (image.Volumes.Count == 0
                && image.Bytes.Length >= LeastBytes
                && image.Extension.ToLowerInvariant() is ".img" or ".hda" or ".hdv" or ".po" or ".2mg"
                && !image.Bytes.AsSpan(Header, Looked).ContainsAnyExcept(image.Bytes[Header]));
    }

    private static (MediaImage Image, PartitionedDisk? Disk) ReadPartitions(MediaImage image)
    {
        if (image.Key is { } key && ImageEdits.Find(key) is { } edit && !edit.Bytes.AsSpan().SequenceEqual(image.Bytes))
        {
            image = image.Again();
        }

        return (image, image.Readings.Select(reading => reading.Partitions).FirstOrDefault(disk => disk is not null));
    }

    private async Task ShowPartitions(PartitionedDisk disk)
    {
        TaskCompletionSource closed = new();
        bool isBusy = false;
        PartitionsView view = new(_overlay);
        view.Resized += (_, length) => _ = Do(() => Change("Resize Partition", (now, number) => now.Resize(number, length)));
        view.Asked += (_, action) => _ = Do(() => action switch
        {
            PartitionAction.Add => AddPartition(view, disk),
            PartitionAction.Resize => ResizePartition(),
            PartitionAction.Move => MovePartition(),
            PartitionAction.Format => FormatPartition(),
            PartitionAction.Delete => Change("Delete Partition", (now, number) => now.Delete(number)),
            PartitionAction.Rename => RenamePartition(),
            PartitionAction.More => More(),
            PartitionAction.Undo => Step(redo: false),
            PartitionAction.Redo => Step(redo: true),
            PartitionAction.Save => SaveNow(),
            _ => Finish()
        });

        _overlay.Children.Add(view);
        Partitions = view;
        Show(block: disk.Partitions.FirstOrDefault(partition => partition.Role == PartitionRole.Volume)?.Blocks.Start ?? int.MaxValue);
        view.FocusList();
        try
        {
            await closed.Task;
        }
        finally
        {
            _overlay.Children.Remove(view);
            Partitions = null;
        }

        // Does one thing to its end, and nothing else that is asked for meanwhile, such as closing the list.
        async Task Do(Func<Task> act)
        {
            if (isBusy || IsWorking()) { return; }
            isBusy = true;
            try
            {
                await act();
            }
            finally
            {
                isBusy = false;
            }
        }

        Task Finish()
        {
            closed.TrySetResult();
            return Task.CompletedTask;
        }

        // The changes of the disk shown, which the active pane can have left meanwhile.
        ImageEdit? Shown() => _partitioned?.Key is { } key ? ImageEdits.Find(key) : null;

        void Show(int block)
        {
            ImageEdit? edit = Shown();
            view.Show(_partitioned?.Name ?? "", disk, block, edit?.LastDone?.Name, edit?.IsChanged == true);
        }

        async Task Step(bool redo)
        {
            if (Shown() is { } edit) { await Undo(edit, redo); }
            await ReadNow(view.Selected.Blocks.Start);
        }

        async Task SaveNow()
        {
            if (Shown() is { IsChanged: true } edit) { _ = await Save(edit); }
            await ReadNow(view.Selected.Blocks.Start);
        }

        // Reads the disk again, and closes the list when it has no table any more, as once its making is undone.
        async Task ReadNow(int block)
        {
            if (_partitioned is not { } image) { return; }
            PartitionedDisk? now = null;
            await Work(async () => (_partitioned, now) = await Task.Run(() => ReadPartitions(image)));
            if (now is null)
            {
                closed.TrySetResult();
                return;
            }

            disk = now;
            Show(block);
        }

        // Makes a change, and selects what has the block given, or else what was not there before it.
        async Task Change(string name, Func<PartitionedDisk, int, byte[]> change, int? block = null)
        {
            HashSet<int> before = [.. disk.Partitions.Select(partition => partition.Blocks.Start)];
            int selected = view.Selected.Blocks.Start;

            // What is selected as it is asked for, which it can be no more by the time the disk is read.
            int number = view.Selected.Partition?.Number ?? 0;
            if (!await ChangePartitions(name, now => change(now, number))) { return; }
            await ReadNow(block ?? selected);
            if (block is null && disk.Partitions.FirstOrDefault(partition => !before.Contains(partition.Blocks.Start)) is { } added)
            {
                Show(added.Blocks.Start);
            }
        }

        async Task AddPartition(PartitionsView view, PartitionedDisk disk)
        {
            const string Title = "Add a Partition";
            BlockRun run = view.Selected.Partition is null ? view.Selected.Blocks : disk.Free.MaxBy(run => run.Length);
            if (await PickKind(Title, disk) is not { } kind) { return; }
            int most = 0;
            await Work(() =>
            {
                most = disk.MostIn(kind, run);
                return Task.CompletedTask;
            });

            if (most == 0) { return; }
            string? size = await InputBox.Show(
                _overlay,
                Title,
                $"Its size in K, or in MB with an M after it, such as 5M; {PartitionSize.Rest} takes the most, {PartitionSize.Text(most)}.",
                PartitionSize.Rest,
                text => SizeProblem(text, 1, most));

            if (size is null) { return; }
            (bool isNamed, string? name) = await PickName(Title, kind);
            if (!isNamed) { return; }
            int? length = PartitionSize.Read(size);
            await Change("Add Partition", (now, _) => now.Add(length, kind, name, within: run));
        }

        async Task ResizePartition()
        {
            (int least, int most) = view.Lengths;
            string? size = await InputBox.Show(
                _overlay,
                "Resize the Partition",
                $"Its size in K, or in MB with an M after it, from {PartitionSize.Text(least)} to {PartitionSize.Text(most)}; {PartitionSize.Rest} is the most.",
                PartitionSize.Typed(view.Selected.Blocks.Length),
                text => SizeProblem(text, least, most));

            if (size is null) { return; }
            await Change("Resize Partition", (now, number) => now.Resize(number, PartitionSize.Read(size) ?? most));
        }

        async Task MovePartition()
        {
            BlockRun own = view.Selected.Blocks;
            BlockRun[] places = [.. disk.Room(view.Selected.Partition?.Number ?? 0).Where(run => run != own)];
            if (places.Length == 0)
            {
                Notify($"No free space has the {PartitionSize.Text(own.Length)} that the partition needs.", "info");
                return;
            }

            string where = string.Join(" or ", places.Select(run => $"{run.Start} to {run.End - own.Length}"));
            int first = places[0].Start == own.Start ? places[0].End - own.Length : places[0].Start;
            string? block = await InputBox.Show(
                _overlay,
                "Move the Partition",
                $"Its first block, which is {own.Start} now: {where}.",
                first.ToString(CultureInfo.InvariantCulture),
                text => Block(text) is { } start && places.Any(run => run.Contains(new(start, own.Length))) ? null : $"Enter a block from {where}.");

            if (block is null || Block(block) is not { } start) { return; }
            await Change("Move Partition", (now, number) => now.Move(number, start), start);
        }

        async Task FormatPartition()
        {
            const string Title = "Format the Partition";
            if (await PickKind(Title, disk) is not { } kind) { return; }
            (bool isNamed, string? name) = await PickName(Title, kind);
            if (isNamed) { await Change("Format Partition", (now, number) => now.Format(number, kind, name)); }
        }

        async Task RenamePartition()
        {
            if (disk.Scheme == PartitionScheme.Atari)
            {
                Notify("An Atari ST's partitions have no names.", "info");
                return;
            }

            string? name = await InputBox.Show(
                _overlay,
                "Rename the Partition",
                "Its name in the partition map. The volume in it keeps its own.",
                view.Selected.Partition?.Name ?? "",
                _ => null);

            if (name is null) { return; }
            await Change("Rename Partition", (now, number) => now.Rename(number, name));
        }

        async Task More()
        {
            List<QuickPickItem<Func<Task>>> items = [];
            bool canEdit = disk.EditProblem is null;
            if (view.Selected.Partition is not null)
            {
                Add("Copy Out…", "Writes its blocks to an image of its own.", CopyOut);
            }

            if (canEdit && view.Selected.Partition is { Role: PartitionRole.Volume } partition)
            {
                Add("Start From It", "The machine starts from this partition.", () => Change("Start From Partition", (now, number) => now.StartFrom(number)));
                if (disk.Scheme != PartitionScheme.Atari)
                {
                    Add("Rename…", "Its name in the partition map.", RenamePartition);
                }

                Add("Change the Type…", $"It is {partition.Type} now.", ChangeType);
                Add("Copy In…", "Puts the volume of an image in it, in place of what it has.", CopyIn);
            }

            if (canEdit && disk.Scheme == PartitionScheme.Apple)
            {
                Add("Put the Macintosh's Driver on the Disk", "Apple's version 7.3.5, in place of the one it has. An Apple II needs none.", PutDriver);
            }

            // A machine's disk has the size that the machine started with.
            if (canEdit && disk.CanSetSize && _partitioned?.Drive is null)
            {
                Add("Change the Disk's Size…", $"It is {PartitionSize.Text(disk.Blocks)} now.", SetSize);
            }

            if (canEdit && disk.Faults.Count != 0)
            {
                Add("Repair the Table", string.Join(" ", disk.Faults), () => Change("Repair Partition Table", (now, _) => now.Repair()));
            }

            if (items.Count == 0)
            {
                Notify(disk.EditProblem ?? "There is nothing more to do here.", "info");
                return;
            }

            QuickPickItem<Func<Task>>? picked = await QuickPick.Show(_overlay, items, "Partitions", "Select what to do");
            if (picked?.Value is { } run) { await run(); }

            void Add(string label, string detail, Func<Task> act) => items.Add(new()
            {
                Label = label, Detail = detail, Value = act
            });
        }

        async Task PutDriver() => await Change("Put Driver on Disk", (now, _) => now.SetDriver(MacScsiDriver.Assemble()), view.Selected.Blocks.Start);

        async Task ChangeType()
        {
            string? type = await InputBox.Show(
                _overlay,
                "Change the Partition's Type",
                "Its type in the partition table. What is in it stays.",
                view.Selected.Partition?.Type ?? "",
                _ => null);

            if (type is null) { return; }
            await Change("Change Partition's Type", (now, number) => now.SetType(number, type));
        }

        async Task SetSize()
        {
            string? size = await InputBox.Show(
                _overlay,
                "Change the Disk's Size",
                "Its size in K, or in MB with an M after it. What is added is free space at its end, and only free space there goes.",
                PartitionSize.Typed(disk.Blocks),
                text => SizeProblem(text, least: 2048, most: (int)(MediaImage.Longest / PartitionedDisk.BlockSize), LeastDisk));

            if (size is null) { return; }
            await Change("Change Disk's Size", (now, _) => now.SetSize(PartitionSize.Read(size) ?? now.Blocks), view.Selected.Blocks.Start);
        }

        async Task CopyOut()
        {
            if (view.Selected.Partition is not { } partition) { return; }
            string name = PartitionBar.NameOf(partition).Replace(":", "", StringComparison.Ordinal);
            string extension = partition.Volume?.FileSystem.Contains("ProDOS", StringComparison.Ordinal) == true ? ".po" : ".img";
            IStorageFile? file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
            {
                Title = "Copy Out the Partition",
                SuggestedFileName = $"{HostFile.SafeName(name)}{extension}",
                FileTypeChoices = [ImageFilter(extension)],
                ShowOverwritePrompt = true
            });

            if (file?.TryGetLocalPath() is not { } path) { return; }
            string? own = _partitioned?.Path;
            await Work(async () =>
            {
                if (own is not null && ImageEdits.IsSame(own, path))
                {
                    throw new IOException("The disk is not replaced with one of its own partitions.");
                }

                if (ImageEdits.Find(path) is { IsChanged: true } edit)
                {
                    throw new IOException($"{edit.Name} has changes that are not saved. Save or undo them first.");
                }

                byte[] image = await Task.Run(() => NewImageFile.Save(path, () => disk.Get(partition.Number), overwrite: true));
                ImageEdits.Replace(path, image);
                await Changed(path);
                Notify($"Copied the partition to {Path.GetFileName(path)}.", "info");
            });
        }

        async Task CopyIn()
        {
            IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
            {
                Title = "Copy an Image Into the Partition"
            });

            if (files.FirstOrDefault()?.TryGetLocalPath() is not { } path) { return; }
            await Change("Copy Into Partition", (now, number) => now.Put(number, MediaImage.Open(path).Bytes));
        }
    }

    // Asks for the table that a blank disk is to have, and makes it.
    private async Task MakeTable(string name)
    {
        const string Macintosh = "Macintosh";
        const string Apple = "Apple II or IIGS";
        const string Atari = "Atari ST";
        bool isBare = _partitioned?.Extension.ToLowerInvariant() is ".img" or ".hda";
        List<QuickPickItem<string>> items =
        [
            Item(Macintosh, "Apple's partition map, with the driver that starts a Macintosh from a SCSI disk."),
            Item(Apple, "Apple's partition map, for the Apple II SCSI Card, which needs no driver.")
        ];

        if (isBare) { items.Add(Item(Atari, "A root sector, as Atari's own programs make it.")); }
        QuickPickItem<string>? picked = await QuickPick.Show(
            _overlay,
            items,
            $"Partitions of {name}",
            "The disk has no partition table. Select the machine to make one for");

        if (picked?.Value is not { } machine) { return; }
        await Work(async () =>
        {
            ImageEdit edit = await Task.Run(() =>
            {
                ImageEdit edit = ImageEdits.For(_partitioned ?? throw new InvalidOperationException("No disk is shown."));
                edit.CheckWritable();
                PartitionScheme scheme = machine == Atari ? PartitionScheme.Atari : PartitionScheme.Apple;
                byte[] made = PartitionedDisk.CreateOn(edit.Bytes, edit.Extension, scheme);
                edit.Apply("Make Partition Table", machine == Macintosh ? MacScsiDriver.Complete(made, edit.Extension) : made);
                return edit;
            });

            await Changed(edit.Path);
        });

        static QuickPickItem<string> Item(string label, string detail) => new()
        {
            Label = label, Detail = detail, Value = label
        };
    }

    // Makes a change to the partitions shown, and says why when it cannot be made.
    private async Task<bool> ChangePartitions(string name, Func<PartitionedDisk, byte[]> change)
    {
        if (_partitioned is not { } image) { return false; }
        bool done = false;
        await Work(async () =>
        {
            ImageEdit edit = await Task.Run(() =>
            {
                ImageEdit edit = ImageEdits.For(image);
                edit.CheckWritable();
                PartitionedDisk disk = ReadPartitions(image).Disk ?? throw new InvalidDataException($"{image.Name} has no partitions any more.");
                edit.Apply(name, change(disk));
                return edit;
            });

            done = true;
            await Changed(edit.Path);
        });

        return done;
    }

    // Asks for the kind of a new volume, when there are several. Null is for none picked.
    private async Task<string?> PickKind(string title, PartitionedDisk disk)
    {
        if (disk.Kinds is [string only]) { return only; }
        IEnumerable<QuickPickItem<string>> kinds = disk.Kinds.Select(each => new QuickPickItem<string>
        {
            Label = KindOf(each).System, Value = each
        });

        return (await QuickPick.Show(_overlay, [.. kinds], title, "Select the kind of volume"))?.Value;
    }

    // Asks for a new volume's name, when it has one, which an Atari's does not here.
    private async Task<(bool IsNamed, string? Name)> PickName(string title, string kind)
    {
        NewImageKind made = KindOf(kind);
        if (made.LongestName == 0) { return (true, null); }
        string? name = await InputBox.Show(_overlay, title, "The volume's name.", NewImage.UsualName, text => NewImage.NameProblem(made, text));
        return (name is not null, name);
    }

    // The kind of disk whose volume is of a partition's kind.
    private static NewImageKind KindOf(string kind)
    {
        string id = kind switch
        {
            "hfs" => "mac-hd",
            "prodos" => "prodos",
            _ => "atarist-hd"
        };

        return NewImage.Kinds.First(each => each.Id == id);
    }

    // Says why a size will not do, or null when it will.
    private static string? SizeProblem(string text, int least, int most, string? tooSmall = null)
    {
        try
        {
            return PartitionSize.Read(text) switch
            {
                { } blocks when blocks < least => tooSmall ?? $"It needs {PartitionSize.Text(least)} or more.",
                { } blocks when blocks > most => $"There is room for {PartitionSize.Text(most)}.",
                _ => null
            };
        }
        catch (ArgumentException)
        {
            return "Enter a number of K, or of MB with an M after it, such as 5M.";
        }
    }

    private static int? Block(string text) =>
        int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int block) ? block : null;
}
