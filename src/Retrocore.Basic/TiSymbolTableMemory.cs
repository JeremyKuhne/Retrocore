// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  A machine's memory with another symbol table as the current one: Extended BASIC's variables as the caller of a
///  running subprogram has them.
/// </summary>
/// <param name="memory">The machine's memory.</param>
/// <param name="table">The address of the symbol table.</param>
internal sealed class TiSymbolTableMemory(IBasicMemory memory, int table) : IBasicMemory
{
    /// <inheritdoc/>
    public bool BigEndian => memory.BigEndian;

    /// <inheritdoc/>
    public byte Read(int address) => address switch
    {
        TiBasicDialect.SymbolTable => (byte)(table >> 8),
        TiBasicDialect.SymbolTable + 1 => (byte)table,
        _ => memory.Read(address)
    };

    /// <inheritdoc/>
    public void Write(int address, byte value) => memory.Write(address, value);
}
