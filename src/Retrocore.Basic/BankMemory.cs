// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  One RAM bank of a machine's memory, read and written through <see cref="IBasicMemory.ReadBank"/> and
///  <see cref="IBasicMemory.WriteBank"/>.
/// </summary>
/// <param name="memory">The machine's memory.</param>
/// <param name="bank">The bank.</param>
internal sealed class BankMemory(IBasicMemory memory, int bank) : IBasicMemory
{
    /// <inheritdoc/>
    public byte Read(int address) => memory.ReadBank(bank, address);

    /// <inheritdoc/>
    public void Write(int address, byte value) => memory.WriteBank(bank, address, value);
}
