// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Zx81;

/// <summary>
///  What an address reaches on a ZX80 or ZX81.
/// </summary>
public enum Zx81MemoryArea
{
    /// <summary>
    ///  The ROM, at <c>$0000</c> and again wherever else A14 is clear.
    /// </summary>
    Rom,

    /// <summary>
    ///  The RAM, at <c>$4000</c> and again wherever else A14 is set.
    /// </summary>
    Ram,

    /// <summary>
    ///  Nothing: from <c>$1000</c> on a ZX80 with its own 4K ROM, whose select needs A12 clear.
    /// </summary>
    Empty
}
