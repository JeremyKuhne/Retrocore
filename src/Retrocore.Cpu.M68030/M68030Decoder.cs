// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Finds what each opcode word has the 68030 do.
/// </summary>
internal static class M68030Decoder
{
    /// <summary>
    ///  The operation of every opcode word.
    /// </summary>
    public static readonly M68030Operation[] Operations = Build();

    private static M68030Operation[] Build()
    {
        var operations = new M68030Operation[1 << 16];
        for (int opcode = 0; opcode < operations.Length; opcode++)
        {
            operations[opcode] = Decode(opcode);
        }

        return operations;
    }

    private static M68030Operation Decode(int opcode) => (opcode >> 12) switch
    {
        0 => DecodeImmediate(opcode),
        1 or 2 or 3 => DecodeMove(opcode),
        4 => DecodeMiscellaneous(opcode),
        5 => DecodeQuick(opcode),
        6 => ((opcode >> 8) & 15) == 1 ? M68030Operation.BranchToSubroutine : M68030Operation.Branch,
        7 => (opcode & 0x100) == 0 ? M68030Operation.MoveQuick : M68030Operation.Illegal,
        10 => M68030Operation.LineA,
        14 => DecodeShift(opcode),
        15 => M68030Operation.LineF,
        _ => DecodeOperation(opcode)
    };

    // An address's mode and register fields as one number: the modes 0 to 6, then 7 and the register.
    private static int Mode(int opcode)
    {
        int mode = (opcode >> 3) & 7;
        return mode < 7 ? mode : 7 + (opcode & 7);
    }

    // The classes of addresses (table 2-4).
    private static bool IsAny(int mode) => mode <= 11;

    private static bool IsData(int mode) => mode != 1 && mode <= 11;

    private static bool IsDataButImmediate(int mode) => mode != 1 && mode <= 10;

    private static bool IsAlterable(int mode) => mode <= 8;

    private static bool IsDataAlterable(int mode) => mode != 1 && mode <= 8;

    private static bool IsMemoryAlterable(int mode) => mode is >= 2 and <= 8;

    private static bool IsControl(int mode) => mode is 2 or (>= 5 and <= 10);

    private static bool IsControlAlterable(int mode) => mode is 2 or (>= 5 and <= 8);

    private static M68030Operation When(bool isValid, M68030Operation operation) =>
        isValid ? operation : M68030Operation.Illegal;

    private static M68030Operation DecodeImmediate(int opcode)
    {
        int mode = Mode(opcode);
        int size = (opcode >> 6) & 3;
        int kind = (opcode >> 9) & 7;
        if ((opcode & 0x100) != 0)
        {
            return mode == 1 ? M68030Operation.MovePeripheral
                : When(size == 0 ? IsData(mode) : IsDataAlterable(mode), M68030Operation.Bit);
        }

        if (kind == 4)
        {
            return When(size == 0 ? IsDataButImmediate(mode) : IsDataAlterable(mode), M68030Operation.Bit);
        }

        if (size == 3)
        {
            if (kind <= 2) { return When(IsControl(mode), M68030Operation.CompareBounds); }

            // CAS has the size in bits 9 and 10: 1 a byte, 2 a word, 3 a long.
            if (kind < 5) { return M68030Operation.Illegal; }
            if (kind >= 6 && mode == 11) { return M68030Operation.CompareAndSwapPair; }
            return When(IsMemoryAlterable(mode), M68030Operation.CompareAndSwap);
        }

        if (kind == 7) { return When(IsMemoryAlterable(mode), M68030Operation.MoveSpace); }
        if (mode == 11) { return When(kind is 0 or 1 or 5 && size <= 1, M68030Operation.ImmediateToStatus); }
        return When(kind == 6 ? IsDataButImmediate(mode) : IsDataAlterable(mode), M68030Operation.ImmediateOperation);
    }

    private static M68030Operation DecodeMove(int opcode)
    {
        bool isByte = opcode >> 12 == 1;
        int source = Mode(opcode);
        int destination = Mode(((opcode >> 3) & 0x38) | ((opcode >> 9) & 7));
        if (!IsAny(source) || (isByte && source == 1)) { return M68030Operation.Illegal; }
        return destination == 1 ? When(!isByte, M68030Operation.MoveAddress)
            : When(IsDataAlterable(destination), M68030Operation.Move);
    }

    private static M68030Operation DecodeMiscellaneous(int opcode)
    {
        int mode = Mode(opcode);
        int size = (opcode >> 6) & 3;
        if ((opcode & 0x100) != 0)
        {
            return size switch
            {
                0 or 2 => When(IsData(mode), M68030Operation.Check),
                3 => (opcode & 0xFF8) == 0x9C0 ? M68030Operation.SignExtend
                    : When(IsControl(mode), M68030Operation.LoadAddress),
                _ => M68030Operation.Illegal
            };
        }

        const M68030Operation status = M68030Operation.MoveFromStatus;
        switch ((opcode >> 9) & 7)
        {
            case 0:
                return When(IsDataAlterable(mode), size == 3 ? status : M68030Operation.NegateExtended);
            case 1:
                return When(IsDataAlterable(mode), size == 3 ? status : M68030Operation.Clear);
            case 2:
                return size == 3 ? When(IsData(mode), M68030Operation.MoveToConditionCodes)
                    : When(IsDataAlterable(mode), M68030Operation.Negate);

            case 3:
                return size == 3 ? When(IsData(mode), M68030Operation.MoveToStatus)
                    : When(IsDataAlterable(mode), M68030Operation.Not);

            case 4:
                return size switch
                {
                    0 => mode == 1 ? M68030Operation.Link : When(IsDataAlterable(mode), M68030Operation.NegateDecimal),
                    1 => mode switch
                    {
                        0 => M68030Operation.Swap,
                        1 => M68030Operation.Breakpoint,
                        _ => When(IsControl(mode), M68030Operation.PushAddress)
                    },
                    _ => mode == 0 ? M68030Operation.SignExtend
                        : When(mode == 4 || IsControlAlterable(mode), M68030Operation.StoreRegisters)
                };

            case 5:
                // TST.B takes no address register, and no immediate data.
                return size == 3 ? When(IsDataAlterable(mode), M68030Operation.TestAndSet)
                    : When(size == 0 ? IsDataButImmediate(mode) : IsAny(mode), M68030Operation.Test);

            case 6:
                return size switch
                {
                    0 => When(IsData(mode), M68030Operation.MultiplyLong),
                    1 => When(IsData(mode), M68030Operation.DivideLong),
                    _ => When(mode == 3 || IsControl(mode), M68030Operation.LoadRegisters)
                };

            default:
                return size switch
                {
                    1 => DecodeControl(opcode),
                    2 => When(IsControl(mode), M68030Operation.JumpToSubroutine),
                    3 => When(IsControl(mode), M68030Operation.Jump),
                    _ => M68030Operation.Illegal
                };
        }
    }

    private static M68030Operation DecodeControl(int opcode) => (opcode & 0x3F) switch
    {
        < 0x10 => M68030Operation.Trap,
        < 0x18 => M68030Operation.Link,
        < 0x20 => M68030Operation.Unlink,
        < 0x30 => M68030Operation.MoveUserStack,
        0x30 => M68030Operation.ResetDevices,
        0x31 => M68030Operation.NoOperation,
        0x32 => M68030Operation.Stop,
        0x33 => M68030Operation.ReturnFromException,
        0x34 => M68030Operation.ReturnAndDeallocate,
        0x35 => M68030Operation.Return,
        0x36 => M68030Operation.TrapOnOverflow,
        0x37 => M68030Operation.ReturnAndRestore,
        0x3A or 0x3B => M68030Operation.MoveControl,
        _ => M68030Operation.Illegal
    };

    private static M68030Operation DecodeQuick(int opcode)
    {
        int mode = Mode(opcode);
        int size = (opcode >> 6) & 3;
        if (size != 3)
        {
            return When(size == 0 ? IsDataAlterable(mode) : IsAlterable(mode), M68030Operation.AddQuick);
        }

        return mode switch
        {
            1 => M68030Operation.DecrementAndBranch,
            9 or 10 or 11 => M68030Operation.TrapOnCondition,
            _ => When(IsDataAlterable(mode), M68030Operation.SetOnCondition)
        };
    }

    // OR, SUB, CMP, AND and ADD, and what shares their lines.
    private static M68030Operation DecodeOperation(int opcode)
    {
        int line = opcode >> 12;
        int mode = Mode(opcode);
        int size = (opcode >> 6) & 3;
        bool isLogic = line is 8 or 12;
        if (size == 3)
        {
            return !isLogic ? When(IsAny(mode), M68030Operation.OperateToAddress)
                : When(IsData(mode), line == 8 ? M68030Operation.Divide : M68030Operation.Multiply);
        }

        if ((opcode & 0x100) == 0)
        {
            return When(isLogic || size == 0 ? IsData(mode) : IsAny(mode), M68030Operation.OperateToData);
        }

        if (line == 11)
        {
            return mode == 1 ? M68030Operation.CompareMemory
                : When(IsDataAlterable(mode), M68030Operation.OperateFromData);
        }

        if (mode > 1) { return When(IsMemoryAlterable(mode), M68030Operation.OperateFromData); }
        if (!isLogic) { return M68030Operation.OperateExtended; }
        if (size == 0) { return M68030Operation.OperateDecimal; }
        if (line == 8) { return size == 1 ? M68030Operation.Pack : M68030Operation.Unpack; }
        return size == 1 || mode == 1 ? M68030Operation.Exchange : M68030Operation.Illegal;
    }

    private static M68030Operation DecodeShift(int opcode)
    {
        int mode = Mode(opcode);
        if ((opcode & 0xC0) != 0xC0) { return M68030Operation.Shift; }
        if ((opcode & 0x800) == 0) { return When(IsMemoryAlterable(mode), M68030Operation.ShiftMemory); }

        // BFTST, BFEXTU, BFEXTS and BFFFO only read, so they take addresses relative to the PC.
        bool reads = ((opcode >> 8) & 7) is 0 or 1 or 3 or 5;
        return When(
            mode == 0 || (reads ? IsControl(mode) : IsControlAlterable(mode)),
            M68030Operation.BitField);
    }
}
