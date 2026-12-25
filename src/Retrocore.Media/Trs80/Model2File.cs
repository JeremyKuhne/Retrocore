// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file's entry in the directory of a disk of the TRS-80 Model II (<see cref="Model2Disk"/>).
/// </summary>
/// <param name="Name">The name, without its padding.</param>
/// <param name="Extension">The extension, without its padding.</param>
/// <param name="Attributes">The entry's first byte.</param>
/// <param name="Position">The entry's place in the directory, from 0.</param>
/// <param name="HashFits">Whether the hash index table has the name's hash.</param>
/// <param name="Locked">Whether nobody deletes the file without a password.</param>
internal sealed record Model2File(string Name, string Extension, byte Attributes, int Position, bool HashFits, bool Locked)
{
    /// <summary>
    ///  Gets the file's name as TRSDOS gives it, <c>NAME/EXT</c>.
    /// </summary>
    internal string FullName => Extension.Length == 0 ? Name : $"{Name}/{Extension}";

    /// <summary>
    ///  Gets whether the file is one of the system's, which <c>DIR</c> leaves out unless it is asked for them.
    /// </summary>
    internal bool IsSystem => (Attributes & 0x80) != 0;

    /// <summary>
    ///  Gets whether the file's records have their own lengths.
    /// </summary>
    internal bool HasVariableRecords => (Attributes & 0x02) != 0;
}
