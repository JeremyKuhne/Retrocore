// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private const I8086Flags ArithmeticFlags = I8086Flags.Carry
        | I8086Flags.Parity
        | I8086Flags.Auxiliary
        | I8086Flags.Zero
        | I8086Flags.Sign
        | I8086Flags.Overflow;

    private static I8086Flags When(bool condition, I8086Flags flag) => condition ? flag : I8086Flags.None;

    // The 8080 has no overflow flag, and in its mode the V30 leaves its own alone.
    private void SetFlags(I8086Flags flags, I8086Flags affected)
    {
        if (!_state.IsNative) { affected &= ~I8086Flags.Overflow; }
        _state.Flags = (_state.Flags & ~affected) | (flags & affected);
    }

    private I8086Flags ResultFlags(int value)
    {
        value &= Mask;
        return When(value == 0, I8086Flags.Zero)
            | When((value & SignBit) != 0, I8086Flags.Sign)
            | When((BitOperations.PopCount((uint)(byte)value) & 1) == 0, I8086Flags.Parity);
    }

    private ushort Add(ushort left, ushort right, bool hasCarry, I8086Flags affected = ArithmeticFlags)
    {
        int mask = Mask;
        int sum = (left & mask) + (right & mask) + (hasCarry ? 1 : 0);
        SetFlags(
            ResultFlags(sum)
                | When(sum > mask, I8086Flags.Carry)
                | When(((left ^ right ^ sum) & 0x10) != 0, I8086Flags.Auxiliary)
                | When((~(left ^ right) & (left ^ sum) & SignBit) != 0, I8086Flags.Overflow),
            affected);

        return (ushort)(sum & mask);
    }

    private ushort Subtract(ushort left, ushort right, bool hasBorrow, I8086Flags affected = ArithmeticFlags)
    {
        int mask = Mask;
        int difference = (left & mask) - (right & mask) - (hasBorrow ? 1 : 0);
        SetFlags(
            ResultFlags(difference)
                | When(difference < 0, I8086Flags.Carry)
                | When(((left ^ right ^ difference) & 0x10) != 0, I8086Flags.Auxiliary)
                | When(((left ^ right) & (left ^ difference) & SignBit) != 0, I8086Flags.Overflow),
            affected);

        return (ushort)(difference & mask);
    }

    // The logical operations clear CF, OF and, which NEC calls undefined, AF.
    private ushort Logic(int value)
    {
        SetFlags(ResultFlags(value), ArithmeticFlags);
        return (ushort)(value & Mask);
    }

    // Adds or subtracts one, which leaves CF alone.
    private ushort Count(ushort value, bool isUp) =>
        isUp
            ? Add(value, 1, hasCarry: false, ArithmeticFlags & ~I8086Flags.Carry)
            : Subtract(value, 1, hasBorrow: false, ArithmeticFlags & ~I8086Flags.Carry);

    // The eight operations that share an encoding. A comparison's result is not stored.
    private ushort Operate(V30Operation operation, ushort left, ushort right) =>
        operation switch
        {
            V30Operation.Add => Add(left, right, hasCarry: false),
            V30Operation.Or => Logic(left | right),
            V30Operation.AddWithCarry => Add(left, right, HasFlag(I8086Flags.Carry)),
            V30Operation.SubtractWithBorrow => Subtract(left, right, HasFlag(I8086Flags.Carry)),
            V30Operation.And => Logic(left & right),
            V30Operation.Xor => Logic(left ^ right),
            _ => Subtract(left, right, hasBorrow: false)
        };

    // Shifts or rotates by a count, which the V30 doesn't mask. Each shift sets the flags, so the last one's stay, also
    // where NEC calls them undefined.
    private ushort Shift(V30Operation operation, ushort value, int count)
    {
        int mask = Mask;
        int sign = SignBit;
        int result = value & mask;
        bool carry = HasFlag(I8086Flags.Carry);
        bool overflow = false;
        bool isLeft = operation switch
        {
            V30Operation.RotateLeft or V30Operation.RotateCarryLeft => true,
            V30Operation.ShiftLeft or V30Operation.ShiftLeftAlias => true,
            _ => false
        };

        for (; count != 0; count--)
        {
            int before = result;
            bool shifted = (before & (isLeft ? sign : 1)) != 0;
            result = isLeft ? (before << 1) & mask : before >> 1;
            bool incoming = operation switch
            {
                V30Operation.RotateLeft or V30Operation.RotateRight => shifted,
                V30Operation.RotateCarryLeft or V30Operation.RotateCarryRight => carry,
                V30Operation.ShiftRightArithmetic => (before & sign) != 0,
                _ => false
            };

            if (incoming) { result |= isLeft ? 1 : sign; }
            carry = shifted;
            overflow = ((before ^ result) & sign) != 0;
        }

        I8086Flags flags = When(carry, I8086Flags.Carry) | When(overflow, I8086Flags.Overflow);
        if (operation < V30Operation.ShiftLeft)
        {
            SetFlags(flags, I8086Flags.Carry | I8086Flags.Overflow);
        }
        else
        {
            SetFlags(flags | ResultFlags(result), ArithmeticFlags);
        }

        return (ushort)result;
    }

    // What the decimal adjustments add to or take from a sum, and the CF and AF they leave.
    private int DecimalCorrection(byte value, out I8086Flags carries)
    {
        bool hasAuxiliary = HasFlag(I8086Flags.Auxiliary);
        bool auxiliary = hasAuxiliary || (value & 0xF) > 9;
        bool carry = HasFlag(I8086Flags.Carry) || value > (hasAuxiliary ? 0x9F : 0x99);
        carries = When(auxiliary, I8086Flags.Auxiliary) | When(carry, I8086Flags.Carry);
        return (auxiliary ? 0x06 : 0) | (carry ? 0x60 : 0);
    }

    private byte AdjustDecimal(byte value, bool isAddition)
    {
        const I8086Flags Carries = I8086Flags.Carry | I8086Flags.Auxiliary;
        ushort correction = (ushort)DecimalCorrection(value, out I8086Flags carries);
        ushort result = isAddition
            ? Add(value, correction, hasCarry: false)
            : Subtract(value, correction, hasBorrow: false);

        SetFlags(carries, Carries);
        return (byte)result;
    }
}
