// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Cpu.Z80;
using Retrocore.Debug.Language;
using Retrocore.Isa;

namespace Retrocore.Debug;

/// <summary>
///  An instruction's nominal clock cycles, for Retrocore Memory's inspector.
/// </summary>
/// <remarks>
///  <para>
///   The Z80's and 8080's instruction sets list their cycles. The 6502 family's describe no timing, and the 6809's
///   only a base that indexed operands and register lists add to, so the instruction is run once on a processor of
///   its own, over memory of zeros with the index registers zero, so no index crosses a page: once with the flags
///   clear and once with them set (the 6809's also with N alone, for a condition that compares N with V), so a branch
///   is taken in one and not the other; for the 65C02's bit branches, BBR
///   and BBS, the byte they test is zero in one run and $FF in the other. The R800's description has the Z80's
///   T-states, so it is run too, without the waits its machine adds.
///  </para>
/// </remarks>
internal static class InstructionCycles
{
    // More than any instruction takes, a 6809 PSHS of every register included.
    private const int MostCycles = 64;

    // The 6809's CC: E F H I N Z V C; interrupts masked.
    private const byte M6809Masked = 0x50;

    // N, Z, V and C all clear, all set, and N alone, so every condition, LBGE's N = V included, is both true and false.
    private static readonly byte[] s_m6809Flags = [0x00, 0x0F, 0x08];

    // Every flag clear, and every one set.
    private static readonly byte[] s_r800Flags = [0x00, 0xFF];

    // The 6502's flags a branch tests.
    private const StatusRegister Flags6502 =
        StatusRegister.Negative | StatusRegister.Overflow | StatusRegister.Zero | StatusRegister.Carry;

    /// <summary>
    ///  Gets an instruction's cycles: when a branch is not taken, and when it is.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>The cycles, or null where the instruction set gives none or the instruction does not finish.</returns>
    public static (int Cycles, int Taken)? Of(in DisassembledInstruction instruction)
    {
        InstructionSet set = instruction.InstructionSet;
        if (ReferenceEquals(set, Z80Isa.InstructionSetR800)) { return OfR800(instruction); }
        bool m6502 = ReferenceEquals(set.Description, M6502Isa.Description);
        bool m6809 = InstructionDocs.IsM6809(set);
        if (!m6502 && !m6809)
        {
            IsaEncoding encoding = instruction.Encoding;
            return encoding.Cycles == 0 ? null : (encoding.Cycles, encoding.CyclesTaken);
        }

        byte[] bytes = BytesOf(instruction);
        int? first;
        int? second;
        if (m6809)
        {
            // RTI pulls every register or only CC and PC as the stacked CC's E flag says, and the HD6309's TFM moves
            // as many bytes as W has, neither of which the instruction shows.
            if (instruction.InstructionName is "RTI" or "TFM") { return null; }
            M6809Variant variant = ReferenceEquals(set.Description, HD6309Isa.Description)
                ? M6809Variant.HD6309
                : M6809Variant.MC6809;

            int? fewest = null;
            int? most = null;
            foreach (byte flags in s_m6809Flags)
            {
                if (Run6809(bytes, (ushort)instruction.Address, variant, flags) is not { } cycles) { return null; }
                fewest = Math.Min(fewest ?? cycles, cycles);
                most = Math.Max(most ?? cycles, cycles);
            }

            first = fewest;
            second = most;
        }
        else
        {
            // A bit branch's zero-page byte, unless it is one of the instruction's own.
            int? tested = null;
            if (instruction.Mnemonic.StartsWith("BB", StringComparison.OrdinalIgnoreCase) && bytes.Length == 3)
            {
                int zeroPage = bytes[1];
                if ((ushort)(zeroPage - (ushort)instruction.Address) >= bytes.Length) { tested = zeroPage; }
            }

            ProcessorVariant m6502Variant = M6502Isa.VariantOf(set);
            first = Run6502(bytes, (ushort)instruction.Address, m6502Variant, flags: false, tested: null);
            second = Run6502(bytes, (ushort)instruction.Address, m6502Variant, flags: true, tested);
        }

        if (first is not { } clear || second is not { } flagged) { return null; }
        return (Math.Min(clear, flagged), Math.Max(clear, flagged));
    }

    /// <summary>
    ///  Gets a 6502 family instruction's cycles when its index crosses a page, where that costs more: the
    ///  absolute,X, absolute,Y and (zp),Y reads.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>The cycles, or null where crossing a page costs nothing more or the instruction is no 6502's.</returns>
    public static int? AcrossPage(in DisassembledInstruction instruction)
    {
        InstructionSet set = instruction.InstructionSet;
        if (!ReferenceEquals(set.Description, M6502Isa.Description)
            || instruction.OpCode.AddressMode is not (AddressMode.AbsoluteIndexedX or AddressMode.AbsoluteIndexedY or AddressMode.ZeroPageIndirectIndexedY))
        {
            return null;
        }

        // With every operand byte, every byte of memory and both index registers $FF, the address and the pointer
        // are $FFFF and $FF more crosses into the next page.
        byte[] bytes = new byte[instruction.Size];
        bytes[0] = instruction.GetByte(0);
        bytes.AsSpan(1).Fill(0xFF);
        ProcessorVariant variant = M6502Isa.VariantOf(set);
        int? straight = Run6502(bytes, (ushort)instruction.Address, variant, flags: false, tested: null);
        int? crossed = Run6502(bytes, (ushort)instruction.Address, variant, flags: false, tested: null, across: true);
        return crossed > straight ? crossed : null;
    }

    private static byte[] BytesOf(in DisassembledInstruction instruction)
    {
        byte[] bytes = new byte[instruction.Size];
        for (int index = 0; index < bytes.Length; index++)
        {
            bytes[index] = instruction.GetByte(index);
        }

        return bytes;
    }

    // An R800 instruction's fewest and most clocks, which only a condition on the flags changes: DJNZ and the repeating
    // instructions take as long the last time. HALT doesn't finish.
    private static (int Cycles, int Taken)? OfR800(in DisassembledInstruction instruction)
    {
        byte[] bytes = BytesOf(instruction);
        ushort address = (ushort)instruction.Address;
        int fewest = int.MaxValue;
        int most = 0;
        foreach (byte flags in s_r800Flags)
        {
            Z80Processor<FlatBus<ushort, byte>> processor = new(Holding(bytes, address), Z80Model.R800);
            processor.Registers = new() { PC = address, SP = (ushort)(address + 0x8000), F = flags };
            ProcessorExecutionResult result = processor.StepInstruction(MostCycles);
            if (result.Stop != StepStop.InstructionRetired || processor.IsWaiting) { return null; }
            fewest = Math.Min(fewest, (int)result.Cycles);
            most = Math.Max(most, (int)result.Cycles);
        }

        return (fewest, most);
    }

    // Memory of zeros, or of $FF, holding the instruction at its address.
    private static FlatBus<ushort, byte> Holding(byte[] bytes, ushort address, byte fill = 0)
    {
        FlatBus<ushort, byte> bus = new(new byte[0x10000]);
        if (fill != 0) { bus.Memory.AsSpan().Fill(fill); }
        for (int index = 0; index < bytes.Length; index++)
        {
            bus.Memory[(ushort)(address + index)] = bytes[index];
        }

        return bus;
    }

    // Runs a 6502 instruction once, giving its cycles, or null where it does not finish, as STP does not; across, in
    // memory of $FF with both index registers $FF.
    private static int? Run6502(byte[] bytes, ushort address, ProcessorVariant variant, bool flags, int? tested, bool across = false)
    {
        FlatBus<ushort, byte> bus = Holding(bytes, address, across ? (byte)0xFF : (byte)0);
        if (tested is { } zeroPage) { bus.Memory[zeroPage] = 0xFF; }
        Processor<FlatBus<ushort, byte>> processor = new(bus, variant);
        ProcessorRegisters registers = processor.Registers;
        registers.ProgramCounter = address;
        if (across) { (registers.X, registers.Y) = (0xFF, 0xFF); }
        StatusRegister status = StatusRegister.Unused | StatusRegister.IRQBDisable;
        if (flags) { status |= Flags6502; }
        registers.Status = status;
        processor.Registers = registers;
        ProcessorExecutionResult result = processor.StepInstruction(MostCycles);
        return result.Stop == StepStop.InstructionRetired ? (int)result.Cycles : null;
    }

    // Runs a 6809 instruction once, with its stacks well away from it, giving its cycles, or null where it does not
    // finish, as SYNC and CWAI do not. The HD6309 is in emulation mode, as after reset. Its memory is not
    // zeros, so that a division from memory divides 0 by a number, which neither traps nor overflows; a division by an
    // immediate 0 traps.
    private static int? Run6809(byte[] bytes, ushort address, M6809Variant variant, byte flags)
    {
        byte fill = variant == M6809Variant.HD6309 ? (byte)1 : (byte)0;
        M6809Processor<FlatBus<ushort, byte>> processor = new(Holding(bytes, address, fill), variant);
        M6809Registers registers = processor.Registers;
        registers.PC = address;
        registers.CC = (byte)(M6809Masked | flags);
        registers.S = (ushort)(address + 0x8000);
        registers.U = (ushort)(address + 0xC000);
        processor.Registers = registers;
        ProcessorExecutionResult result = processor.StepInstruction(MostCycles);
        return result.Stop == StepStop.InstructionRetired ? (int)result.Cycles : null;
    }
}
