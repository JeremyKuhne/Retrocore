// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  What a line of source has for a reader of the p-System's version IV.0 listings.
/// </summary>
/// <param name="Text">Its code, without comments and with its strings emptied.</param>
/// <param name="StartsBlock">Whether a procedure's, unit's or program's code starts on it, with <c>BEGIN</c>.</param>
/// <param name="EndsBlock">Whether such code ends on it.</param>
/// <param name="EndsUnit">Whether it has the <c>END</c> of a unit without code of its own.</param>
internal sealed record PSystemCode(string Text, bool StartsBlock, bool EndsBlock, bool EndsUnit)
{
    /// <summary>
    ///  Gets whether it ends a unit's <c>INTERFACE</c>.
    /// </summary>
    internal bool StartsImplementation => Text.StartsWith("IMPLEMENTATION", StringComparison.OrdinalIgnoreCase);
}
