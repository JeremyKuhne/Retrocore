// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Images sorted into titles for a library, as someone looks at them before they are added: titles can be left out, changed,
///  grouped and split.
/// </summary>
internal sealed class ImageImport
{
    private readonly ImageSorter _sorter;
    private readonly List<ImportedTitle> _titles;

    /// <summary>
    ///  Takes what was sorted.
    /// </summary>
    /// <param name="sorter">What sorted it, which adds it.</param>
    /// <param name="sorted">The images sorted.</param>
    internal ImageImport(ImageSorter sorter, SortedImages sorted)
    {
        _sorter = sorter;
        Sorted = sorted;
        _titles = [.. sorted.Titles.Select(title => new ImportedTitle(title, needsLook: title.Look.Count != 0))];
    }

    /// <summary>
    ///  Gets what was sorted, whose images that are not added stay as they were.
    /// </summary>
    internal SortedImages Sorted { get; }

    /// <summary>
    ///  Gets the titles not added yet, in order.
    /// </summary>
    internal IReadOnlyList<ImportedTitle> Titles => _titles;

    /// <summary>
    ///  Gets whether a title was changed, grouped, split or left out, which is lost when they are not added.
    /// </summary>
    internal bool IsChanged { get; private set; }

    /// <summary>
    ///  Gets whether some of the titles to be added have a file that can be moved into the library.
    /// </summary>
    internal bool CanMove => _titles.Any(title => title.Included && title.Title.Images.Any(image => _sorter.CanMove(image.Path)));

    /// <summary>
    ///  Gets whether the images of every title are in the library already, which copies none of them.
    /// </summary>
    internal bool IsInLibrary => _titles.All(title => title.Title.Images.All(image => _sorter.IsInLibrary(image.Path)));

    /// <summary>
    ///  Gets or sets whether files copied into the library are named after their titles, as <see cref="ImageOf.NamesFiles"/> says.
    /// </summary>
    internal bool NamesFiles
    {
        get => _sorter.NamesFiles;
        set => _sorter.NamesFiles = value;
    }

    /// <summary>
    ///  Takes titles in, or leaves them out.
    /// </summary>
    /// <param name="titles">The titles.</param>
    /// <param name="included">Whether to add them.</param>
    internal void Include(IEnumerable<ImportedTitle> titles, bool included)
    {
        foreach (ImportedTitle title in titles) { title.Included = included; }
        IsChanged = true;
    }

    /// <summary>
    ///  Changes a title.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="to">What it is to be, as <see cref="SortedTitle.With"/> gives it, or with other labels.</param>
    internal void Change(ImportedTitle title, SortedTitle to)
    {
        SortedTitle was = title.Title;

        // What the change settles goes, and the rest stays.
        bool isRenamed = to.Name != was.Name;
        List<string> look =
        [
            .. LookAt(to),
            .. was.Look.Where(why => why switch
            {
                SortedTitle.FileName or SortedTitle.VolumeName => !isRenamed,
                SortedTitle.SameName => !isRenamed,
                SortedTitle.MixedPlatforms => to.Platform == was.Platform,
                SortedTitle.GuessedVersion => !isRenamed && to.Release == was.Release,
                SortedTitle.GuessedSides => to.Images.SequenceEqual(was.Images),
                SortedTitle.NoPlatform or SortedTitle.NotApart => false,
                _ => why != InLibrary(was) && !was.NearCopies.Contains(why)
            })
        ];

        title.Problem = null;
        title.Title = to with { Look = look };
        LookAgain();
        IsChanged = true;
    }

    /// <summary>
    ///  Makes several titles one, with the details of the first and the images of them all. It is taken in when any
    ///  of them was.
    /// </summary>
    /// <param name="titles">The titles, in order.</param>
    /// <returns>The one title, in the first's place.</returns>
    /// <exception cref="ArgumentException">There are fewer than two.</exception>
    internal ImportedTitle Group(IReadOnlyList<ImportedTitle> titles)
    {
        if (titles.Count < 2) { throw new ArgumentException("Only several titles can be made one."); }
        SortedTitle first = titles[0].Title;
        SortedTitle whole = first with { Images = [.. titles.SelectMany(title => title.Title.Images)], Look = [] };
        ImportedTitle group = new(whole with
        {
            Look = LookAt(whole)
        }, needsLook: titles.Any(title => title.NeedsLook || title.Problem is not null))
        {
            Included = titles.Any(title => title.Included)
        };

        _titles[_titles.IndexOf(titles[0])] = group;
        _titles.RemoveAll(titles.Contains);
        LookAgain();
        IsChanged = true;
        return group;
    }

    /// <summary>
    ///  Makes each image of a title a title of its own, by the name in its file's name, or by its file's whole name
    ///  where two would be one title again, with a number after a second file of one name.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>The titles, in its place.</returns>
    /// <exception cref="ArgumentException">It has only one image.</exception>
    internal IReadOnlyList<ImportedTitle> Split(ImportedTitle title)
    {
        IReadOnlyList<SortedImage> images = title.Title.Images;
        if (images.Count < 2) { throw new ArgumentException("Only a title with several images can be split."); }
        string[] stems = [.. images.Select(image => Path.GetFileNameWithoutExtension(image.From))];
        string[] names = [.. stems.Select(stem => ImageName.Of(stem).Title)];

        // Disks 1 and 2 of one name would be one title again, and so would two files of one name, from two folders.
        if (names.Distinct(StringComparer.OrdinalIgnoreCase).Count() != names.Length)
        {
            HashSet<string> taken = [with(StringComparer.OrdinalIgnoreCase)];
            names = [.. stems.Select(stem =>
            {
                string name = stem;
                for (int number = 2; !taken.Add(name); number++) { name = $"{stem} {number}"; }
                return name;
            })];
        }

        List<ImportedTitle> parts = [];
        foreach ((int at, SortedImage image) in images.Index())
        {
            Dictionary<string, string> sources = [with(title.Title.Sources)];
            sources["name"] = "file name";
            SortedTitle part = title.Title with
            {
                Name = names[at], Sources = sources, Images = [image with
                {
                    Label = null, LabelFrom = null
                }], Look = []
            };

            parts.Add(new(part with
            {
                Look = LookAt(part)
            }, title.NeedsLook || title.Problem is not null)
            {
                Included = title.Included
            });
        }

        int place = _titles.IndexOf(title);
        _titles.RemoveAt(place);
        _titles.InsertRange(place, parts);
        LookAgain();
        IsChanged = true;
        return parts;
    }

    /// <summary>
    ///  Adds the titles that are taken in to the library, each with all of its images or none, off the caller's thread. One that is
    ///  added is no longer among <see cref="Titles"/>, and one that can't be says why.
    /// </summary>
    /// <param name="move">Whether to delete the files that images were copied from.</param>
    /// <param name="keep">
    ///  Gives the files not to delete, such as a disk in a drive. It is asked before each title.
    /// </param>
    /// <param name="cancellation">Stops it before the next title.</param>
    /// <param name="progress">Told how many titles are done, and of how many; or null.</param>
    /// <returns>What was added.</returns>
    internal async Task<ImportResult> AddAsync(
        bool move,
        Func<IReadOnlySet<string>> keep,
        CancellationToken cancellation,
        Action<int, int>? progress = null)
    {
        ImportedTitle[] titles = [.. _titles.Where(title => title.Included)];
        List<(string File, string Why)> left = [];
        int added = 0;
        int images = 0;
        int failed = 0;
        foreach ((int at, ImportedTitle title) in titles.Index())
        {
            if (cancellation.IsCancellationRequested) { return new(added, images, failed, left, Stopped: true); }
            progress?.Invoke(at, titles.Length);
            SortedTitle adding = title.Title;
            IReadOnlySet<string> kept = keep();
            try
            {
                left.AddRange(await Task.Run<IReadOnlyList<(string, string)>>(
                    () =>
                    {
                        if (move) { return _sorter.Move(adding, kept); }
                        _sorter.Add(adding);
                        return [];
                    },
                    CancellationToken.None));

                added++;
                images += adding.Images.Count;
                _titles.Remove(title);
            }
            catch (Exception exception) when (exception is ArgumentException or InvalidOperationException or InvalidDataException or IOException or UnauthorizedAccessException)
            {
                failed++;
                title.Problem = exception.Message;
            }
        }

        return new(added, images, failed, left, Stopped: false);
    }

    // Says which titles would be one release once they are added, and no more that others have a name that they don't.
    private void LookAgain()
    {
        Dictionary<string, int> names = [with(StringComparer.OrdinalIgnoreCase)];
        Dictionary<string, int> releases = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (ImportedTitle title in _titles)
        {
            names[title.Title.Name] = names.GetValueOrDefault(title.Title.Name) + 1;
            releases[KeyOf(title.Title)] = releases.GetValueOrDefault(KeyOf(title.Title)) + 1;
        }

        foreach (ImportedTitle title in _titles)
        {
            List<string> look =
            [
                .. title.Title.Look.Where(why => why != SortedTitle.SameRelease && (why != SortedTitle.SameName || names[title.Title.Name] > 1))
            ];

            if (releases[KeyOf(title.Title)] > 1) { look.Add(SortedTitle.SameRelease); }
            if (!look.SequenceEqual(title.Title.Look)) { title.Title = title.Title with { Look = look }; }
        }

        static string KeyOf(SortedTitle title) => $"{title.Name}\n{title.Release}\n{title.Platform}";
    }

    private static bool IsApart(SortedTitle title) =>
        title.Images.Select(image => image.Label?.ToUpperInvariant()).Distinct().Count() == title.Images.Count;

    private string? InLibrary(SortedTitle title) => _sorter.InLibrary(title.Name, title.Release, title.Platform);

    private List<string> LookAt(SortedTitle title)
    {
        List<string> look = [.. title.NearCopies];
        if (InLibrary(title) is { } has) { look.Add(has); }
        if (title.Platform is null) { look.Add(SortedTitle.NoPlatform); }
        if (!IsApart(title)) { look.Add(SortedTitle.NotApart); }
        return look;
    }
}
