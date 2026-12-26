// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  A part of a stored line of Locomotive BASIC.
/// </summary>
/// <param name="Kind">What it is.</param>
/// <param name="Start">Its first byte.</param>
/// <param name="Length">How many bytes it has.</param>
internal readonly record struct LocomotiveElement(LocomotiveElementKind Kind, int Start, int Length)
{
    /// <summary>
    ///  Gets the first byte after it.
    /// </summary>
    internal int End => Start + Length;
}
