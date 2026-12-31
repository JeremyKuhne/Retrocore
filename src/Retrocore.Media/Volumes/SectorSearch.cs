// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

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
    // How many bytes are given on each side of what was found.
    private const int Around = 16;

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
    ///  Looks in a sector.
    /// </summary>
    /// <param name="sector">The sector's bytes.</param>
    /// <param name="hasScreenCodes">
    ///  Whether text can also be as an Apple II's screen has it in inverse and flashing: the characters from <c>@</c> to
    ///  <c>_</c> as $00-$1F and $40-$5F, and those from the space to <c>?</c> as $20-$3F and $60-$7F (Apple II Reference
    ///  Manual, "The Text Mode").
    /// </param>
    /// <returns>The first place that has it, or null.</returns>
    public SectorMatch? Find(ReadOnlySpan<byte> sector, bool hasScreenCodes)
    {
        SectorMatch? first = null;
        int count = 0;
        for (int at = 0; at <= sector.Length - _wanted.Length; at++)
        {
            bool isPlain = IsAt(sector[at..], isScreen: false);
            if (!isPlain && !(_isText && hasScreenCodes && IsAt(sector[at..], isScreen: true))) { continue; }
            count++;
            first ??= Match(sector, at, isScreen: !isPlain);
            at += _wanted.Length - 1;
        }

        return first is null
            ? null
            : first with
            {
                Count = count
            };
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

    private SectorMatch Match(ReadOnlySpan<byte> sector, int at, bool isScreen)
    {
        int end = at + _wanted.Length;
        int from = Math.Max(0, at - Around);
        int to = Math.Min(sector.Length, end + Around);

        // Bytes in hex have spaces between them.
        string before = Shown(sector[from..at]);
        string after = Shown(sector[end..to]);
        if (!_isText && before.Length != 0) { before += " "; }
        if (!_isText && after.Length != 0) { after = $" {after}"; }
        return new(at, _wanted.Length, before, Shown(sector[at..end]), after, Count: 1);

        string Shown(ReadOnlySpan<byte> bytes)
        {
            System.Text.StringBuilder shown = new();
            foreach (byte value in bytes)
            {
                if (!_isText)
                {
                    if (shown.Length != 0) { shown.Append(' '); }
                    shown.Append(value.ToString("X2", CultureInfo.InvariantCulture));
                    continue;
                }

                char character = Character(value, isScreen);
                shown.Append(character is >= ' ' and <= '~' ? character : '.');
            }

            return shown.ToString();
        }
    }

    private static char Character(byte value, bool isScreen)
    {
        if (!isScreen || value >= 0x80) { return (char)(value & 0x7F); }
        int code = value & 0x3F;
        return (char)(code < 0x20 ? code + 0x40 : code);
    }
}
