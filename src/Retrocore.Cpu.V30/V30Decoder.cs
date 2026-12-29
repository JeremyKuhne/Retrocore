// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  Says which routine runs each opcode and what the decoder does before it.
/// </summary>
internal static class V30Decoder
{
    private const V30OpcodeTraits Word = V30OpcodeTraits.Word;
    private const V30OpcodeTraits ModRM = V30OpcodeTraits.ModRM;
    private const V30OpcodeTraits ReadsMemory = V30OpcodeTraits.ModRM | V30OpcodeTraits.Reads;

    /// <summary>
    ///  Gets the V30's own opcodes.
    /// </summary>
    internal static V30OpcodeInfo[] Native { get; } = Build(DecodeNative);

    /// <summary>
    ///  Gets the opcodes that follow <c>0F</c>.
    /// </summary>
    internal static V30OpcodeInfo[] Extended { get; } = Build(DecodeExtended);

    /// <summary>
    ///  Gets the 8080's opcodes.
    /// </summary>
    internal static V30OpcodeInfo[] Emulation { get; } = Build(DecodeEmulation);

    /// <summary>
    ///  Gets the opcodes that follow <c>ED</c> in 8080 mode.
    /// </summary>
    internal static V30OpcodeInfo[] EmulationExtended { get; } = Build(opcode => opcode switch
    {
        0xED => Info(V30Routine.CallNative, Word),
        0xFD => Info(V30Routine.LeaveEmulation, Word),
        _ => Info(V30Routine.Nothing, Word)
    });

    private static V30OpcodeInfo[] Build(Func<int, V30OpcodeInfo> decode)
    {
        V30OpcodeInfo[] table = new V30OpcodeInfo[256];
        for (int opcode = 0; opcode < table.Length; opcode++) { table[opcode] = decode(opcode); }
        return table;
    }

    private static V30OpcodeInfo Info(V30Routine routine, V30OpcodeTraits traits = V30OpcodeTraits.None) =>
        new(routine, traits);

    private static V30OpcodeInfo DecodeNative(int opcode)
    {
        // Most opcodes in pairs work on bytes when even and on words when odd.
        V30OpcodeTraits width = (opcode & 1) != 0 ? Word : V30OpcodeTraits.None;
        if (opcode < 0x40)
        {
            return (opcode & 7) switch
            {
                0 or 1 => Info(V30Routine.Arithmetic, ReadsMemory | width),
                2 or 3 => Info(V30Routine.ArithmeticToRegister, ReadsMemory | width),
                4 or 5 => Info(V30Routine.ArithmeticAccumulator, width),
                6 when opcode < 0x20 => Info(V30Routine.PushSegment, Word),
                7 when opcode is 0x07 or 0x17 or 0x1F => Info(V30Routine.PopSegment, Word | V30OpcodeTraits.Segment),
                _ => opcode switch
                {
                    0x27 or 0x2F => Info(V30Routine.DecimalAdjust),
                    0x37 or 0x3F => Info(V30Routine.AsciiAdjust),
                    _ => Info(V30Routine.Prefix, Word | V30OpcodeTraits.Immediate)
                }
            };
        }

        return opcode switch
        {
            < 0x50 => Info(V30Routine.CountRegister, Word),
            < 0x58 => Info(V30Routine.PushRegister, Word),
            < 0x60 => Info(V30Routine.PopRegister, Word),
            0x60 => Info(V30Routine.PushAll, Word),
            0x61 => Info(V30Routine.PopAll, Word),
            0x62 => Info(V30Routine.Bound, ReadsMemory | Word),

            // The V30 has no 63, and FPO2 is for a coprocessor.
            0x63 or 0x66 or 0x67 => Info(V30Routine.Nothing, ReadsMemory | Word),
            0x64 or 0x65 => Info(V30Routine.Prefix, Word | V30OpcodeTraits.Immediate),
            0x68 => Info(V30Routine.PushWord, Word),
            0x69 or 0x6B => Info(V30Routine.MultiplyImmediate, ReadsMemory | Word),
            0x6A => Info(V30Routine.PushByte, Word),
            0x6C or 0x6D => Info(V30Routine.InputString, width),
            0x6E or 0x6F => Info(V30Routine.OutputString, width),
            < 0x80 => Info(V30Routine.JumpConditional, Word),
            < 0x84 => Info(V30Routine.ArithmeticImmediate, ReadsMemory | width),
            0x84 or 0x85 => Info(V30Routine.Test, ReadsMemory | width),
            0x86 or 0x87 => Info(V30Routine.Exchange, ReadsMemory | width),
            0x88 or 0x89 => Info(V30Routine.Store, ModRM | width),
            0x8A or 0x8B => Info(V30Routine.Load, ReadsMemory | width),
            0x8C => Info(V30Routine.StoreSegment, ModRM | V30OpcodeTraits.Writes | Word | V30OpcodeTraits.Segment),
            0x8D => Info(V30Routine.LoadAddress, ModRM | Word),
            0x8E => Info(V30Routine.LoadSegment, ReadsMemory | Word | V30OpcodeTraits.Segment),
            0x8F => Info(V30Routine.PopOperand, ModRM | Word),
            < 0x98 => Info(V30Routine.ExchangeAccumulator, Word),
            0x98 => Info(V30Routine.ExtendByte, Word),
            0x99 => Info(V30Routine.ExtendWord, Word),
            0x9A => Info(V30Routine.CallFar, Word),
            0x9B => Info(V30Routine.Wait, Word),
            0x9C => Info(V30Routine.PushFlags, Word),
            0x9D => Info(V30Routine.PopFlags, Word),
            0x9E => Info(V30Routine.StoreFlags, Word),
            0x9F => Info(V30Routine.LoadFlags, Word),
            0xA0 or 0xA1 => Info(V30Routine.LoadDirect, width),
            0xA2 or 0xA3 => Info(V30Routine.StoreDirect, width),
            0xA4 or 0xA5 => Info(V30Routine.MoveString, width),
            0xA6 or 0xA7 => Info(V30Routine.CompareString, width),
            0xA8 or 0xA9 => Info(V30Routine.TestAccumulator, width),
            0xAA or 0xAB => Info(V30Routine.StoreString, width),
            0xAC or 0xAD => Info(V30Routine.LoadString, width),
            0xAE or 0xAF => Info(V30Routine.ScanString, width),
            < 0xB8 => Info(V30Routine.LoadImmediate),
            < 0xC0 => Info(V30Routine.LoadImmediate, Word),
            0xC0 or 0xC1 => Info(V30Routine.ShiftImmediate, ReadsMemory | width),
            0xC2 or 0xCA => Info(V30Routine.ReturnAndDrop, Word),
            0xC3 => Info(V30Routine.Return, Word),
            0xC4 or 0xC5 => Info(V30Routine.LoadPointer, ReadsMemory | Word),
            0xC6 or 0xC7 => Info(V30Routine.StoreImmediate, ModRM | width),
            0xC8 => Info(V30Routine.Enter, Word),
            0xC9 => Info(V30Routine.Leave, Word),
            0xCB => Info(V30Routine.ReturnFar, Word),
            0xCC => Info(V30Routine.Breakpoint, Word),
            0xCD => Info(V30Routine.SoftwareInterrupt, Word),
            0xCE => Info(V30Routine.InterruptOnOverflow, Word),
            0xCF => Info(V30Routine.ReturnFromInterrupt, Word),
            0xD0 or 0xD1 => Info(V30Routine.ShiftOnce, ReadsMemory | width),
            0xD2 or 0xD3 => Info(V30Routine.ShiftByCount, ReadsMemory | width),
            0xD4 => Info(V30Routine.AsciiAdjustMultiply),
            0xD5 => Info(V30Routine.AsciiAdjustDivide),
            0xD6 or 0xD7 => Info(V30Routine.Translate),
            < 0xE0 => Info(V30Routine.Nothing, ReadsMemory | Word),
            0xE0 or 0xE1 => Info(V30Routine.LoopWhile, Word),
            0xE2 => Info(V30Routine.Loop, Word),
            0xE3 => Info(V30Routine.JumpCountZero, Word),
            0xE4 or 0xE5 => Info(V30Routine.Input, width),
            0xE6 or 0xE7 => Info(V30Routine.Output, width),
            0xE8 => Info(V30Routine.CallNear, Word),
            0xE9 => Info(V30Routine.JumpNear, Word),
            0xEA => Info(V30Routine.JumpFar, Word),
            0xEB => Info(V30Routine.JumpShort, Word),
            0xEC or 0xED => Info(V30Routine.InputVariable, width),
            0xEE or 0xEF => Info(V30Routine.OutputVariable, width),
            0xF6 or 0xF7 or 0xFE or 0xFF => Info(V30Routine.Group, ReadsMemory | width | V30OpcodeTraits.Group),
            _ => Info(V30Routine.Prefix, Word | V30OpcodeTraits.Immediate)
        };
    }

    private static V30OpcodeInfo DecodeExtended(int opcode)
    {
        V30OpcodeTraits width = (opcode & 1) != 0 ? Word : V30OpcodeTraits.None;
        return opcode switch
        {
            >= 0x10 and < 0x20 => Info(V30Routine.Bit, ReadsMemory | width),
            0x20 or 0x22 or 0x26 => Info(V30Routine.DecimalString),
            0x28 or 0x2A => Info(V30Routine.RotateDigit, ReadsMemory),
            0x31 or 0x39 => Info(V30Routine.InsertBits, ModRM | Word),
            0x33 or 0x3B => Info(V30Routine.ExtractBits, ModRM | Word),
            0xFF => Info(V30Routine.EnterEmulation, Word),
            _ => Info(V30Routine.Nothing, Word)
        };
    }

    private static V30OpcodeInfo DecodeEmulation(int opcode)
    {
        if (opcode is >= 0x40 and < 0x80)
        {
            return opcode == 0x76
                ? Info(V30Routine.Prefix, V30OpcodeTraits.Immediate)
                : Info(V30Routine.EmulationMove);
        }

        if (opcode is >= 0x80 and < 0xC0) { return Info(V30Routine.EmulationArithmetic); }
        return opcode < 0x40 ? DecodeEmulationLow(opcode) : DecodeEmulationHigh(opcode);
    }

    private static V30OpcodeInfo DecodeEmulationLow(int opcode) =>
        (opcode & 7) switch
        {
            1 => (opcode & 8) == 0
                ? Info(V30Routine.EmulationLoadPair, Word)
                : Info(V30Routine.EmulationAddPair, Word),
            2 => opcode switch
            {
                0x02 or 0x12 => Info(V30Routine.EmulationStoreIndirect),
                0x0A or 0x1A => Info(V30Routine.EmulationLoadIndirect),
                0x22 => Info(V30Routine.EmulationStoreDirect, Word),
                0x2A => Info(V30Routine.EmulationLoadDirect, Word),
                0x32 => Info(V30Routine.EmulationStoreDirect),
                _ => Info(V30Routine.EmulationLoadDirect)
            },
            3 => Info(V30Routine.EmulationCountPair, Word),
            4 or 5 => Info(V30Routine.EmulationCount),
            6 => Info(V30Routine.EmulationMoveImmediate),
            7 => opcode switch
            {
                0x27 => Info(V30Routine.EmulationDecimalAdjust),
                0x2F => Info(V30Routine.EmulationComplement, Word),
                0x37 or 0x3F => Info(V30Routine.Prefix, Word | V30OpcodeTraits.Immediate),
                _ => Info(V30Routine.EmulationRotate)
            },
            _ => Info(V30Routine.Nothing, Word)
        };

    private static V30OpcodeInfo DecodeEmulationHigh(int opcode) =>
        opcode switch
        {
            0xC3 => Info(V30Routine.EmulationJump, Word),
            0xC9 => Info(V30Routine.EmulationReturn, Word),
            0xCD => Info(V30Routine.EmulationCall, Word),
            0xD3 => Info(V30Routine.EmulationOutput),
            0xDB => Info(V30Routine.EmulationInput),
            0xE3 => Info(V30Routine.EmulationExchangeStack, Word),
            0xE9 => Info(V30Routine.EmulationJumpIndirect, Word),
            0xEB => Info(V30Routine.EmulationExchange, Word),
            0xF9 => Info(V30Routine.EmulationSetStack, Word),
            0xED or 0xF3 or 0xFB => Info(V30Routine.Prefix, Word | V30OpcodeTraits.Immediate),
            0xF1 => Info(V30Routine.EmulationPopFlags, Word),
            0xF5 => Info(V30Routine.EmulationPushFlags, Word),
            _ => (opcode & 7) switch
            {
                0 => Info(V30Routine.EmulationReturnConditional, Word),
                1 when (opcode & 8) == 0 => Info(V30Routine.EmulationPop, Word),
                2 => Info(V30Routine.EmulationJumpConditional, Word),
                4 => Info(V30Routine.EmulationCallConditional, Word),
                5 when (opcode & 8) == 0 => Info(V30Routine.EmulationPush, Word),
                6 => Info(V30Routine.EmulationArithmeticImmediate),
                7 => Info(V30Routine.EmulationRestart, Word),
                _ => Info(V30Routine.Nothing, Word)
            }
        };
}
