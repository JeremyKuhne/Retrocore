// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The MC6800's programmer-visible registers.
/// </summary>
public struct M6800Registers
{
    /// <summary>
    ///  Gets or sets accumulator A.
    /// </summary>
    public byte A { readonly get; set; }

    /// <summary>
    ///  Gets or sets accumulator B.
    /// </summary>
    public byte B { readonly get; set; }

    /// <summary>
    ///  Gets or sets index register X.
    /// </summary>
    public ushort X { readonly get; set; }

    /// <summary>
    ///  Gets or sets stack pointer S.
    /// </summary>
    public ushort S { readonly get; set; }

    /// <summary>
    ///  Gets or sets the program counter.
    /// </summary>
    public ushort PC { readonly get; set; }

    /// <summary>
    ///  Gets or sets the condition code register.
    /// </summary>
    public byte CC { readonly get; set; }
}
