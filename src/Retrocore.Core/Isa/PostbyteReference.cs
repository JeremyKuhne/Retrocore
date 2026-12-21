// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  What a decoded postbyte field refers to.
/// </summary>
public enum PostbyteReference : byte
{
    /// <summary>
    ///  No static address: registers, a register list, or an offset from a register.
    /// </summary>
    None,

    /// <summary>
    ///  An address used directly: one computed from the program counter, such as the MC6809's <c>Table,PCR</c>, or
    ///  the direct-page byte of the HD6309's <c>LDBT A,7,$20,2</c>.
    /// </summary>
    Target,

    /// <summary>
    ///  A pointer read from a static address, such as the MC6809's <c>[$FFFE]</c> or <c>[Table,PCR]</c>.
    /// </summary>
    Pointer
}
