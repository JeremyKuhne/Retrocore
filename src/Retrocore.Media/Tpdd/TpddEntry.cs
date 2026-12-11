// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  A file in a TPDD directory, as the drive reports it.
/// </summary>
/// <param name="Name">The name, 24 bytes, padded as it was written (with spaces, as the Model 100's DOSes do).</param>
/// <param name="Attribute">The attribute byte, <c>'F'</c> for every file the Model 100's DOSes write.</param>
/// <param name="Size">The size in bytes.</param>
public sealed record TpddEntry(byte[] Name, byte Attribute, int Size)
{
    /// <summary>
    ///  The bytes of a file's name.
    /// </summary>
    public const int NameSize = 24;

    /// <summary>
    ///  The largest file the drive keeps: 65,534 bytes.
    /// </summary>
    public const int MaxSize = 65534;

    /// <summary>
    ///  Gets the name as text, without its padding.
    /// </summary>
    public string Text => TpddNames.ToText(Name);
}
