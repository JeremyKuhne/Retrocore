// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  How much of the 68030's data bus a device uses, which it says as it ends each cycle (MC68030UM 7.2.1, dynamic bus
///  sizing). The processor runs as many cycles as an operand takes.
/// </summary>
public enum M68030PortSize : byte
{
    /// <summary>
    ///  All 32 bits. The only size a device that ends a cycle with STERM has.
    /// </summary>
    Long,

    /// <summary>
    ///  16 bits, on the data bus's upper half.
    /// </summary>
    Word,

    /// <summary>
    ///  8 bits, on the data bus's top byte.
    /// </summary>
    Byte
}
