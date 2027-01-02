// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  An effective address as its text gives it.
/// </summary>
internal struct M68030ParsedAddress
{
    /// <summary>
    ///  Gets or sets the mode and register.
    /// </summary>
    internal uint Bits { get; set; }

    /// <summary>
    ///  Gets or sets the index word, but for the displacement in a brief one.
    /// </summary>
    internal uint Word { get; set; }

    /// <summary>
    ///  Gets or sets the address, displacement or immediate, or empty when there is none.
    /// </summary>
    internal ReadOnlyMemory<char> Expression { get; set; }

    /// <summary>
    ///  Gets or sets the displacement added after memory indirection, or empty when there is none.
    /// </summary>
    internal ReadOnlyMemory<char> Outer { get; set; }
}
