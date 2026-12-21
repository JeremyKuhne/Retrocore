// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  Precomputed opcode-to-memory-operation table shared across all <see cref="W65C816Processor{TBus}"/>
///  instantiations so reference-type buses avoid generic static dictionary lookups.
/// </summary>
internal static class W65C816MemoryTable
{
    private static readonly (MemoryOperation Operation, MemoryAddressing Addressing)[] s_encodings = Build();

    /// <summary>
    ///  Gets the memory operation and addressing form for an opcode byte.
    /// </summary>
    /// <param name="opcode">The opcode byte.</param>
    /// <returns>The decoded memory operation and addressing form.</returns>
    internal static (MemoryOperation Operation, MemoryAddressing Addressing) Get(byte opcode) => s_encodings[opcode];

    private static (MemoryOperation Operation, MemoryAddressing Addressing)[] Build()
    {
        InstructionSet set = W65C816Isa.Set;
        (MemoryOperation Operation, MemoryAddressing Addressing)[] table =
            new (MemoryOperation Operation, MemoryAddressing Addressing)[256];

        foreach (IsaEncoding encoding in set.Encodings)
        {
            string mnemonic = set.MnemonicName(encoding.Mnemonic);
            if (!Enum.TryParse(mnemonic, ignoreCase: true, out MemoryOperation operation)) { continue; }

            string name = set.GetForm(encoding.Form).Name;
            if (!Enum.TryParse(name, out MemoryAddressing addressing))
            {
                throw new InvalidOperationException($"Unexpected W65C816 memory form: {mnemonic} {name}.");
            }

            table[encoding.Opcode] = (operation, addressing);
        }

        return table;
    }
}
