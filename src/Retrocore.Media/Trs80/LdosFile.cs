// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file's entry in an LDOS disk's directory.
/// </summary>
/// <param name="Name">The name, without its padding.</param>
/// <param name="Extension">The extension, without its padding.</param>
/// <param name="Attributes">
///  The entry's first byte: the protection level in bits 0 to 2, invisible in bit 3, in use in bit 4, and a system file
///  in bit 6.
/// </param>
/// <param name="Length">The file's bytes.</param>
/// <param name="Sectors">The sectors it uses.</param>
/// <param name="Position">The entry's position in the hash index table.</param>
/// <param name="HashFits">Whether the hash index table has the name's hash.</param>
/// <param name="Locked">Whether nobody deletes the file without a password.</param>
internal sealed record LdosFile(string Name, string Extension, byte Attributes, int Length, int Sectors, int Position, bool HashFits, bool Locked)
{
    /// <summary>
    ///  Gets the file's name as LDOS gives it, <c>NAME/EXT</c>.
    /// </summary>
    internal string FullName => Extension.Length == 0 ? Name : $"{Name}/{Extension}";
}
