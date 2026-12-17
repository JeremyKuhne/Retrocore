// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A drive that makes blank media of the kinds its device information lists as insertable blanks, for a host to write
///  as a new image and insert.
/// </summary>
public interface IBlankMediumSource
{
    /// <summary>
    ///  Makes a blank medium, of the kind the drive takes.
    /// </summary>
    /// <param name="kind">The kind's id.</param>
    /// <param name="size">The units of a kind with a chosen size, or null for a kind of one size.</param>
    /// <returns>The medium, not yet changed.</returns>
    /// <exception cref="ArgumentException">
    ///  The drive makes no such kind, or the size is missing, out of the kind's range, or given for a kind of one size.
    /// </exception>
    IMedium CreateBlank(string kind, int? size);
}
