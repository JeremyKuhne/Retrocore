// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A tab of the media window: the place it shows, the places it came from, and how its list is sorted and filtered.
/// </summary>
/// <param name="location">The place it opens at.</param>
internal sealed class MediaTab(MediaLocation location)
{
    private readonly Stack<MediaLocation> _back = new();
    private readonly Stack<MediaLocation> _forward = new();

    /// <summary>
    ///  Gets the place it shows.
    /// </summary>
    internal MediaLocation Location { get; private set; } = location;

    /// <summary>
    ///  Gets or sets what the place holds, or null until it is read.
    /// </summary>
    internal MediaListing? Listing { get; set; }

    /// <summary>
    ///  Gets or sets the rows to select once the list is shown, by name, and by path on an image where known, or none
    ///  for the first; and none again once they are.
    /// </summary>
    internal IReadOnlyCollection<(string Name, string? Path)> Select { get; set; } = [];

    /// <summary>
    ///  Gets the column sorted by.
    /// </summary>
    internal MediaSort Sort { get; private set; }

    /// <summary>
    ///  Gets whether the sort is from the last to the first.
    /// </summary>
    internal bool Descending { get; private set; }

    /// <summary>
    ///  Gets or sets the text a row's name must have to show.
    /// </summary>
    internal string Filter { get; set; } = "";

    /// <summary>
    ///  Gets whether there is a place to go back to.
    /// </summary>
    internal bool CanGoBack => _back.Count != 0;

    /// <summary>
    ///  Gets whether there is a place to go forward to.
    /// </summary>
    internal bool CanGoForward => _forward.Count != 0;

    /// <summary>
    ///  Gets or sets the rows selected, which sorting keeps, showing another tab too, and a filter those it shows.
    /// </summary>
    internal IReadOnlyList<MediaItem> Selected { get; set; } = [];

    /// <summary>
    ///  Gets the rows as sorted and filtered, folders first.
    /// </summary>
    internal IReadOnlyList<MediaItem> Rows
    {
        get
        {
            if (Listing is null) { return []; }
            IEnumerable<MediaItem> rows = Listing.Items;
            if (Filter.Length != 0)
            {
                rows = rows.Where(item => item.Name.Contains(Filter, StringComparison.CurrentCultureIgnoreCase));
            }

            StringComparer names = StringComparer.CurrentCultureIgnoreCase;
            IOrderedEnumerable<MediaItem> folders = rows.OrderBy(item => item.Kind != MediaItemKind.Folder);
            return Sort switch
            {
                MediaSort.Name => [.. Descending ? folders.ThenByDescending(item => item.Name, names) : folders.ThenBy(item => item.Name, names)],
                MediaSort.Type => [.. Descending ? folders.ThenByDescending(item => item.Type, names) : folders.ThenBy(item => item.Type, names)],
                MediaSort.Size => [.. Descending ? folders.ThenByDescending(item => item.Size) : folders.ThenBy(item => item.Size)],
                MediaSort.Detail => [.. Descending ? folders.ThenByDescending(item => item.DetailOrder) : folders.ThenBy(item => item.DetailOrder)],
                _ => [.. folders]
            };
        }
    }

    /// <summary>
    ///  Goes to a place, which Back leaves.
    /// </summary>
    /// <param name="to">The place.</param>
    /// <param name="select">The name of the row to select there, or null for the first.</param>
    internal void Go(MediaLocation to, string? select = null)
    {
        _back.Push(Location);
        _forward.Clear();
        Show(to, select);
    }

    /// <summary>
    ///  Shows a place in this one's stead.
    /// </summary>
    /// <param name="to">The place.</param>
    /// <param name="select">The name of the row to select there, or null for the first.</param>
    internal void Show(MediaLocation to, string? select = null)
    {
        Location = to;
        Listing = null;
        Filter = "";
        Select = select is null ? [] : [(select, null)];
        Selected = [];
    }

    /// <summary>
    ///  Shows the same place as it was read again, with the rows of the same names selected, and the same filter. Back
    ///  and forward lead to the image as it was read again too.
    /// </summary>
    /// <param name="now">The place as it is now.</param>
    internal void Refresh(MediaLocation now)
    {
        if (Location is ImageLocation { Image: { } before } && now is ImageLocation { Image: { } after })
        {
            Renew(_back);
            Renew(_forward);

            void Renew(Stack<MediaLocation> places)
            {
                MediaLocation[] renewed = [.. places.Select(place => place is ImageLocation on && on.Image == before ? on.On(after) : place)];
                places.Clear();
                foreach (MediaLocation place in renewed.Reverse()) { places.Push(place); }
            }
        }

        if (Selected.Count != 0) { Select = [.. Selected.Select(item => (item.Name, item.File?.Path))]; }
        Location = now;
        Listing = null;
        Selected = [];
    }

    /// <summary>
    ///  Gets or sets the disk that this was last read again for as the machine changed it, so that one that does not read
    ///  is tried once.
    /// </summary>
    internal DiskStamp? Followed { get; set; }

    /// <summary>
    ///  Has the same place on an image as it is now, as its list is read.
    /// </summary>
    /// <param name="now">The place as it is now.</param>
    internal void Renew(MediaLocation now) => Location = now;

    /// <summary>
    ///  Goes back a place.
    /// </summary>
    internal void Back()
    {
        if (!CanGoBack) { return; }
        MediaLocation from = Location;
        _forward.Push(from);
        MediaLocation to = _back.Pop();
        Show(to, from.Parent is { } parent && parent.Location.Path == to.Path ? parent.Name : null);
    }

    /// <summary>
    ///  Goes forward a place.
    /// </summary>
    internal void Forward()
    {
        if (!CanGoForward) { return; }
        _back.Push(Location);
        Show(_forward.Pop());
    }

    /// <summary>
    ///  Sorts by a column, and again by it the other way.
    /// </summary>
    /// <param name="column">The column. The third press gives the place's own order back.</param>
    internal void SortBy(MediaSort column)
    {
        if (Sort != column)
        {
            Sort = column;
            Descending = false;
        }
        else if (!Descending)
        {
            Descending = true;
        }
        else
        {
            Sort = MediaSort.None;
            Descending = false;
        }
    }
}
