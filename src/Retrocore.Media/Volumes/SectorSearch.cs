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
///   Each sector is searched by itself, so what goes on from one into the next is not found.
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
    ///  Looks in the sectors of a volume.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="map">Its map.</param>
    /// <param name="filesOnly">Whether to look only in the sectors that files have.</param>
    /// <param name="hasScreenCodes">
    ///  Whether text can also be as an Apple II's screen has it in inverse and flashing: the characters from <c>@</c> to
    ///  <c>_</c> as $00-$1F and $40-$5F, and those from the space to <c>?</c> as $20-$3F and $60-$7F (Apple II Reference
    ///  Manual, "The Text Mode").
    /// </param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The places that have it, in the map's order. A sector that does not read has none.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    public IEnumerable<SectorMatch> Find(
        ISectorVolume volume,
        SectorMap map,
        bool filesOnly,
        bool hasScreenCodes,
        CancellationToken cancellation = default)
    {
        for (int index = 0; index < map.Sectors.Count; index++)
        {
            cancellation.ThrowIfCancellationRequested();
            if (filesOnly && map.Sectors[index].Files.Count == 0) { continue; }
            byte[] sector;
            try
            {
                sector = volume.ReadSector(index);
            }
            catch (InvalidDataException)
            {
                continue;
            }

            int at = 0;
            while ((at = Next(sector, at, hasScreenCodes)) >= 0)
            {
                yield return new(index, at, _wanted.Length);
                at += _wanted.Length;
            }
        }
    }

    private int Next(ReadOnlySpan<byte> sector, int from, bool hasScreenCodes)
    {
        for (int at = from; at <= sector.Length - _wanted.Length; at++)
        {
            if (IsAt(sector[at..], isScreen: false) || (_isText && hasScreenCodes && IsAt(sector[at..], isScreen: true)))
            {
                return at;
            }
        }

        return -1;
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
