// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Tpdd;

/// <summary>
///  Converts TPDD file names, 24 bytes padded with spaces, to and from text.
/// </summary>
public static class TpddNames
{
    /// <summary>
    ///  Gets a name as text: its bytes as Latin-1, without the trailing spaces and zeros that pad it.
    /// </summary>
    /// <param name="name">The name's bytes.</param>
    /// <returns>The text.</returns>
    public static string ToText(ReadOnlySpan<byte> name) => Encoding.Latin1.GetString(Trim(name));

    /// <summary>
    ///  Gets a name's bytes without the trailing spaces and zeros that pad it.
    /// </summary>
    /// <param name="name">The name's bytes.</param>
    /// <returns>The name without its padding.</returns>
    public static ReadOnlySpan<byte> Trim(ReadOnlySpan<byte> name)
    {
        int length = Math.Min(name.Length, TpddEntry.NameSize);
        while (length > 0 && name[length - 1] is (byte)' ' or 0) { length--; }
        return name[..length];
    }

    /// <summary>
    ///  Makes a name's 24 bytes from text, padded with spaces.
    /// </summary>
    /// <param name="text">The text, 24 Latin-1 characters at most.</param>
    /// <returns>The name.</returns>
    /// <exception cref="ArgumentException">The text is longer than 24 bytes or not Latin-1.</exception>
    public static byte[] FromText(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        if (text.Length > TpddEntry.NameSize || text.Any(c => c > 0xFF))
        {
            throw new ArgumentException($"A TPDD name is at most {TpddEntry.NameSize} Latin-1 characters.", nameof(text));
        }

        byte[] name = new byte[TpddEntry.NameSize];
        name.AsSpan().Fill((byte)' ');
        Encoding.Latin1.GetBytes(text, name);
        return name;
    }

    /// <summary>
    ///  Gets whether two names are the same file's: equal once their padding is set aside.
    /// </summary>
    /// <param name="left">A name.</param>
    /// <param name="right">Another.</param>
    /// <returns>Whether they match.</returns>
    public static bool Same(ReadOnlySpan<byte> left, ReadOnlySpan<byte> right) => Trim(left).SequenceEqual(Trim(right));
}
