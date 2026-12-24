// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  How the ImageWriter II prints its characters.
/// </summary>
internal enum ImageWriterQuality
{
    /// <summary>
    ///  Fast, with columns two thirds of a dot apart, of which two side by side never have the same wire.
    /// </summary>
    Draft,

    /// <summary>
    ///  As the first ImageWriter does.
    /// </summary>
    Correspondence,

    /// <summary>
    ///  In two passes, with twice as many rows of dots and, but for the proportional characters, twice as many columns.
    /// </summary>
    NearLetter
}
