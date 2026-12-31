// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Looks for text or bytes in a disk's sectors, whatever has them: files, the system, the directory, or nothing since a
///  file was deleted.
/// </summary>
/// <remarks>
///  <para>
///   What goes on from one of a file's sectors into its next is found too, where the file as its volume reads it has it.
///  </para>
/// </remarks>
public sealed class SectorSearch
{
    private readonly byte[] _wanted;
    private readonly bool _isText;

    private SectorSearch(byte[] wanted, bool isText)
    {
        _wanted = wanted;
        _isText = isText;
    }

    /// <summary>
    ///  Makes a search for text, in either case, whether or not its characters have their top bits set.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The search, or null when the text has characters that are not ASCII's.</returns>
    public static SectorSearch? ForText(string text)
    {
        ArgumentException.ThrowIfNullOrEmpty(text);
        return text.AsSpan().ContainsAnyExceptInRange(' ', '~')
            ? null
            : new([.. text.Select(character => (byte)char.ToUpperInvariant(character))], isText: true);
    }

    /// <summary>
    ///  Makes a search for bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The search.</returns>
    public static SectorSearch ForBytes(ReadOnlySpan<byte> bytes)
    {
        ArgumentOutOfRangeException.ThrowIfZero(bytes.Length);
        return new(bytes.ToArray(), isText: false);
    }

    /// <summary>
    ///  Gets how many bytes are sought.
    /// </summary>
    public int Length => _wanted.Length;

    /// <summary>
    ///  Looks in the sectors of a volume.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="map">Its map.</param>
    /// <param name="filesOnly">Whether to look only in the sectors that files have.</param>
    /// <param name="hasScreenCodes">
    ///  Whether text can also be as an Apple II's screen has it, as for <see cref="Find"/>.
    /// </param>
    /// <param name="most">How many to find within sectors before stopping.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The places that have it, in the map's order. A sector that does not read has none.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    public IReadOnlyList<SectorMatch> FindOn(
        ISectorVolume volume,
        SectorMap map,
        bool filesOnly,
        bool hasScreenCodes,
        int most,
        CancellationToken cancellation = default)
    {
        List<SectorMatch> found = [];
        for (int index = 0; index < map.Sectors.Count && found.Count < most; index++)
        {
            cancellation.ThrowIfCancellationRequested();
            if (filesOnly && map.Sectors[index].Files.Count == 0) { continue; }
            if (SectorOf(volume, index) is not { } sector) { continue; }
            foreach (int at in Find(sector, hasScreenCodes))
            {
                found.Add(new([new(index, at, Length)]));
                if (found.Count == most) { break; }
            }
        }

        if (Length > 1 && found.Count < most) { found.AddRange(Across(volume, map, hasScreenCodes, cancellation)); }
        return [.. found.OrderBy(match => match.Parts[0].Sector).ThenBy(match => match.Parts[0].Offset)];
    }

    /// <summary>
    ///  Looks in bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <param name="hasScreenCodes">
    ///  Whether text can also be as an Apple II's screen has it in inverse and flashing: the characters from <c>@</c> to
    ///  <c>_</c> as $00-$1F and $40-$5F, and those from the space to <c>?</c> as $20-$3F and $60-$7F (Apple II Reference
    ///  Manual, "The Text Mode").
    /// </param>
    /// <returns>The offsets that have it, none within the one before.</returns>
    public IEnumerable<int> Find(byte[] bytes, bool hasScreenCodes)
    {
        ArgumentNullException.ThrowIfNull(bytes);
        for (int at = 0; at <= bytes.Length - Length; at++)
        {
            bool isIt = IsAt(bytes.AsSpan(at), isScreen: false)
                || (_isText && hasScreenCodes && IsAt(bytes.AsSpan(at), isScreen: true));

            if (!isIt) { continue; }
            yield return at;
            at += Length - 1;
        }
    }

    // What goes on from one of a file's sectors into its next.
    private List<SectorMatch> Across(ISectorVolume volume, SectorMap map, bool hasScreenCodes, CancellationToken cancellation)
    {
        Dictionary<string, List<int>> chains = [];
        for (int index = 0; index < map.Sectors.Count; index++)
        {
            SectorUse use = map.Sectors[index];
            if (use.Order < 0) { continue; }
            foreach (string file in use.Files)
            {
                if (!chains.TryGetValue(file, out List<int>? chain)) { chains[file] = chain = []; }
                chain.Add(index);
            }
        }

        List<SectorMatch> found = [];
        foreach ((string file, List<int> chain) in chains)
        {
            if (chain.Count < 2) { continue; }
            chain.Sort((one, other) => map.Sectors[one].Order.CompareTo(map.Sectors[other].Order));
            List<SectorMatch> crossing = [];

            // The last bytes read, one fewer than are sought, and where each is.
            List<(byte Value, int Sector, int Offset)> before = [];
            foreach (int index in chain)
            {
                cancellation.ThrowIfCancellationRequested();
                byte[]? sector = SectorOf(volume, index);
                if (sector is null)
                {
                    before.Clear();
                    continue;
                }

                int end = Math.Max(map.LinkAtStart, sector.Length - map.LinkAtEnd);
                int next = Math.Min(end, map.LinkAtStart + Length - 1);
                List<(byte Value, int Sector, int Offset)> joined = [.. before];
                for (int at = map.LinkAtStart; at < next; at++)
                {
                    joined.Add((sector[at], index, at));
                }

                foreach (int at in Find([.. joined.Select(each => each.Value)], hasScreenCodes))
                {
                    IEnumerable<SectorPart> parts = joined
                        .Skip(at)
                        .Take(Length)
                        .GroupBy(each => each.Sector)
                        .Select(part => new SectorPart(part.Key, part.First().Offset, part.Count()));

                    crossing.Add(new([.. parts]));
                }

                for (int at = Math.Max(map.LinkAtStart, end - Length + 1); at < end; at++)
                {
                    before.Add((sector[at], index, at));
                }

                if (before.Count >= Length) { before.RemoveRange(0, before.Count - Length + 1); }
            }

            // A file can also have sectors that hold none of its contents, such as a list of the others, and those of two
            // parts. What only seems to go on there is not in what its volume reads.
            if (crossing.Count != 0 && Holds(volume, file, hasScreenCodes)) { found.AddRange(crossing); }
        }

        return found;
    }

    private bool Holds(ISectorVolume volume, string file, bool hasScreenCodes)
    {
        try
        {
            return Find(volume.Read(file), hasScreenCodes).Any();
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
        {
            return false;
        }
    }

    private static byte[]? SectorOf(ISectorVolume volume, int index)
    {
        try
        {
            return volume.ReadSector(index);
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    private bool IsAt(ReadOnlySpan<byte> bytes, bool isScreen)
    {
        for (int index = 0; index < _wanted.Length; index++)
        {
            int value = _isText ? char.ToUpperInvariant(Character(bytes[index], isScreen)) : bytes[index];
            if (value != _wanted[index]) { return false; }
        }

        return true;
    }

    private static char Character(byte value, bool isScreen)
    {
        if (!isScreen || value >= 0x80) { return (char)(value & 0x7F); }
        int code = value & 0x3F;
        return (char)(code < 0x20 ? code + 0x40 : code);
    }
}
