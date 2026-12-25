// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  One side of a 5¼-inch disk of 48 tracks to an inch, read from its captures: the tracks that have data of their own, by the
///  quarter track that the head was on.
/// </summary>
/// <remarks>
///  <para>
///   The drive that read the disk can have 40 tracks or 80. One of 80 has each of the disk's at every other one, and what it hears
///   between them is the tracks on either side.
///  </para>
/// </remarks>
/// <typeparam name="T">What a track is read as.</typeparam>
/// <param name="Step">The drive's tracks for each of the disk's, 1 or 2.</param>
/// <param name="Tracks">The tracks, by quarter track.</param>
/// <param name="Captured">The quarter tracks that the captures have, those given up among them.</param>
internal sealed record FluxSide<T>(int Step, IReadOnlyDictionary<int, T> Tracks, IReadOnlyList<int> Captured)
{
    // More tracks than a 40-track drive can step to.
    private const int MostTracks = 44;

    // The whole tracks that say whose disk it is. The first is in a format that the machine's ROM reads.
    private const int TellingTracks = 3;

    /// <summary>
    ///  Lists the whole tracks that were captured and have nothing that is kept.
    /// </summary>
    internal IEnumerable<int> Lost => Captured.Where(place => place % 4 == 0 && !Tracks.ContainsKey(place)).Select(place => place / 4);

    /// <summary>
    ///  Reads captures as a side of a disk.
    /// </summary>
    /// <param name="captures">The side's captures, any number of each track.</param>
    /// <param name="read">
    ///  Reads captures of one place as the track of the number given, from 0: the track and how many of that track's sectors
    ///  it has, or null when it has nothing to keep.
    /// </param>
    /// <param name="quarterTracks">The quarter tracks that the disk has room for; those past them are left out.</param>
    /// <param name="known">The step, when the disk's other side has told it.</param>
    /// <returns>The side, or null when its tracks have no such sectors.</returns>
    internal static FluxSide<T>? Read(
        IEnumerable<FluxCapture> captures,
        Func<IEnumerable<FluxCapture>, int, (T Track, int Sectors)?> read,
        int quarterTracks,
        int? known = null)
    {
        List<IGrouping<int, FluxCapture>> places =
        [
            .. captures
                .GroupBy(capture => capture.QuarterTrack ?? capture.Cylinder * 4)
                .Where(place => place.Key < quarterTracks * 2)
                .OrderBy(place => place.Key)
        ];

        int step = known ?? FindStep(places, read);
        if (step == 0) { return null; }
        places.RemoveAll(place => place.Key % step != 0 || place.Key / step >= quarterTracks);
        Dictionary<int, (T Track, int Sectors)> tracks = [];
        Add(places.Where(place => place.Key / step % 4 == 0));

        // Data between two tracks is only its own when neither has sectors, as the head reads some of both there.
        HashSet<int> whole = [.. tracks.Where(track => track.Value.Sectors != 0).Select(track => track.Key)];
        places.RemoveAll(place => place.Key / step % 4 != 0 && Beside(place.Key / step).Any(whole.Contains));
        Add(places.Where(place => place.Key / step % 4 != 0));
        return new(
            step,
            tracks.ToDictionary(track => track.Key, track => track.Value.Track),
            [.. places.Select(place => place.Key / step)]);

        void Add(IEnumerable<IGrouping<int, FluxCapture>> some)
        {
            foreach ((int quarter, (T, int)? track) in some
                .AsParallel()
                .Select(place => (place.Key / step, read(place, place.Key / step / 4)))
                .ToArray())
            {
                if (track is { } found) { tracks.Add(quarter, found); }
            }
        }
    }

    // A drive of 80 tracks has each of the disk's 40 at every other one, whose sectors give half its number. Track 0 has the same
    // number either way, so when no other has sectors, as on a protected disk, the tracks there are tell. The odd ones come last,
    // as a drive of 80 tracks can hear the disk's tracks on either side there.
    private static int FindStep(
        List<IGrouping<int, FluxCapture>> places,
        Func<IEnumerable<FluxCapture>, int, (T Track, int Sectors)?> read)
    {
        int step = 0;
        int[] looked = [0, 0];
        bool isWide = places.Count != 0 && places[^1].Key >= MostTracks * 4;
        foreach (IGrouping<int, FluxCapture> place in places.Where(place => place.Key % 4 == 0).OrderBy(place => place.Key % 8))
        {
            if (step == 0 && looked[place.Key % 8 / 4]++ >= TellingTracks) { continue; }
            bool isEach = read(place, place.Key / 4) is { Sectors: > 0 };
            if (!isEach && (place.Key % 8 != 0 || read(place, place.Key / 8) is not { Sectors: > 0 })) { continue; }
            bool isTelling = place.Key != 0 && place.Key % 8 == 0;
            step = isEach && (isTelling || !isWide) ? 1 : 2;
            if (isTelling) { break; }
        }

        return step;
    }

    // The whole tracks on either side of a place, or the nearer one of a quarter track.
    private static int[] Beside(int quarter) => (quarter % 4) switch
    {
        1 => [quarter - 1],
        2 => [quarter - 2, quarter + 2],
        3 => [quarter + 1],
        _ => []
    };
}
