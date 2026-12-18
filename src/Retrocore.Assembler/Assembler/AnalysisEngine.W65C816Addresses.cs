// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

internal sealed partial class AnalysisEngine
{
    private W65C816AddressFacts[]? _inferredAddresses;

    private static W65C816AddressFacts TransferAddresses(
        in DisassembledInstruction instruction, int mode, W65C816AddressFacts before)
    {
        byte opcode = instruction.GetByte(0);
        bool native = (mode & ModeE) == 0;
        ushort? directPage = opcode switch
        {
            0x5B => before.ImmediateAccumulator,
            0x2B => null,
            _ => before.DirectPage
        };

        byte? dataBank = opcode switch
        {
            // A move into PBR can overwrite the bank operand it refetches on the next iteration.
            0x44 or 0x54 => instruction.GetByte(1) != (byte)(instruction.Address >> 16) ? instruction.GetByte(1) : null,
            0xAB => native && before.PushedProgramBank ? (byte)(instruction.Address >> 16) : null,
            _ => before.DataBank
        };

        ushort? immediateAccumulator = opcode == 0xA9 && (mode & ModeM) == 0 ? (ushort)instruction.Operand : null;
        return new(directPage, dataBank, immediateAccumulator, opcode == 0x4B && native);
    }

    private uint? InferredMemoryAddress(int offset, in DisassembledInstruction instruction)
    {
        if (_inferredAddresses is not { } inferred) { return null; }
        W65C816AddressFacts facts = inferred[offset];
        OperandForm form = instruction.Form;
        if (facts.DataBank is byte bank
            && form.Role == OperandRole.Memory
            && !form.IsIndexed
            && form.AddressBank == IsaBankSource.Data
            && form.Field(0) == OperandFieldKind.Word)
        {
            return ((uint)bank << 16) | instruction.Operand;
        }

        if (facts.DirectPage is ushort direct
            && form.Name is "DirectPage" or "DirectPageIndirect" or "DirectPageIndirectLong" or "StackDirectIndirect")
        {
            return unchecked((ushort)(direct + instruction.Operand));
        }

        return null;
    }
}
