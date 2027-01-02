// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The registers that an address's brackets name.
/// </summary>
[Flags]
internal enum M68030AddressParts : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  A base register.
    /// </summary>
    Base = 1,

    /// <summary>
    ///  The base register is one the address leaves out.
    /// </summary>
    NoBase = 2,

    /// <summary>
    ///  An index register.
    /// </summary>
    Index = 4,

    /// <summary>
    ///  The index register is one the address leaves out.
    /// </summary>
    NoIndex = 8
}
