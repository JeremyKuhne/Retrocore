// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  What a decoded ext field refers to.
/// </summary>
public enum ExtensionReference : byte
{
    /// <summary>
    ///  No static address: a register, an offset from one, an immediate or a register list.
    /// </summary>
    None,

    /// <summary>
    ///  An address computed from the program counter, such as a branch target or the 68000's <c>[Label,PC]</c>.
    /// </summary>
    Target,

    /// <summary>
    ///  An absolute address, such as the 68000's <c>[$FC0000]</c>.
    /// </summary>
    Address
}
