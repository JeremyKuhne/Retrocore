// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The box over a disk's map that finds text or bytes in its sectors, and goes from one match to the next.
/// </summary>
/// <param name="selected">Gives the selected sector's place in the map.</param>
internal sealed class SectorFinder(Func<int> selected) : FindBar("Find in sectors", hasFiles: true)
{
    private ImageLocation? _on;
    private ISectorVolume? _volume;
    private SectorMap? _map;
    private IReadOnlyList<SectorMatch> _matches = [];

    /// <summary>
    ///  Occurs when a match is gone to.
    /// </summary>
    internal event EventHandler<SectorMatch>? Went;

    /// <summary>
    ///  Occurs when the sectors that have a match change.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets the sectors that have a match.
    /// </summary>
    internal IReadOnlySet<int> Sectors { get; private set; } = new HashSet<int>();

    /// <summary>
    ///  Gets the match gone to, or null once a sector without it is selected.
    /// </summary>
    internal SectorMatch? Match => At < 0 ? null : _matches[At];

    /// <summary>
    ///  Looks in another volume from now on, or in the same one after a change. What was sought is sought again, and
    ///  leaves the selection.
    /// </summary>
    /// <param name="on">Where the volume is.</param>
    /// <param name="volume">The volume.</param>
    /// <param name="map">Its map.</param>
    internal void Use(ImageLocation on, ISectorVolume volume, SectorMap map)
    {
        bool isSame = _on is not null && _on.Number == on.Number && ReferenceEquals(_on.Image.Bytes, on.Image.Bytes);
        (_on, _volume, _map) = (on, volume, map);
        if (!isSame) { Again(); }
    }

    /// <summary>
    ///  Says which match is shown, as another sector is selected.
    /// </summary>
    internal void Follow()
    {
        if (Match is { } match && !match.Parts.Any(part => part.Sector == selected())) { Leave(); }
    }

    /// <inheritdoc/>
    protected override async Task<int> Look(string text, SectorSearch search, bool isHex, bool filesOnly, CancellationToken cancellation)
    {
        if (_volume is not { } volume || _map is not { } map) { return 0; }
        bool hasScreenCodes = volume is RawDisk || FilePreview.IsApple(volume.FileSystem);
        IReadOnlyList<SectorMatch> matches = await Task.Run(
            () => search.FindOn(volume, map, filesOnly, hasScreenCodes, MostMatches, cancellation),
            cancellation);

        cancellation.ThrowIfCancellationRequested();
        Leave();
        Take(matches);
        return matches.Count;
    }

    /// <inheritdoc/>
    protected override void Forget() => Take([]);

    /// <inheritdoc/>
    protected override void Show(int at) => Went?.Invoke(this, _matches[at]);

    /// <inheritdoc/>
    protected override int Nearest(bool isNext)
    {
        int from = selected();
        for (int step = 0; step < _matches.Count; step++)
        {
            int at = isNext ? step : _matches.Count - 1 - step;
            int sector = _matches[at].Parts[0].Sector;
            if (isNext ? sector >= from : sector < from) { return at; }
        }

        return -1;
    }

    private void Take(IReadOnlyList<SectorMatch> matches)
    {
        _matches = matches;
        Sectors = matches.SelectMany(match => match.Parts).Select(part => part.Sector).ToHashSet();
        Changed?.Invoke(this, EventArgs.Empty);
    }
}
