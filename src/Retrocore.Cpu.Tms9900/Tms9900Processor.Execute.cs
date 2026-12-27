// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.Tms9900.Tms9900Status;

namespace Retrocore.Cpu.Tms9900;

public sealed partial class Tms9900Processor<TBus>
{
    // Runs an instruction whose first word has been read and decoded, its machine cycles 1 and 2. Each method below
    // makes the rest in the order of [MC], the Complete Listing of Machine Cycles, whose numbers the comments give; X
    // calls it for the instruction it executes.
    private void Execute(ushort opcode)
    {
        if (opcode >= 0x4000)
        {
            ExecuteDualOperand(opcode);
        }
        else if (opcode >= 0x2000)
        {
            ExecuteFormatThree(opcode);
        }
        else if (opcode >= 0x1000)
        {
            ExecuteJumpOrCruBit(opcode);
        }
        else if (opcode >= 0x0C00)
        {
            Undefined();
        }
        else if (opcode >= 0x0800)
        {
            ExecuteShift(opcode);
        }
        else if (opcode >= 0x0780)
        {
            Undefined();
        }
        else if (opcode >= 0x0400)
        {
            ExecuteSingleOperand(opcode);
        }
        else if (opcode >= 0x0200)
        {
            ExecuteImmediateOrControl(opcode);
        }
        else
        {
            Undefined();
        }
    }

    // The undefined opcodes, >0000->01FF, >0320->033F, >0780->07FF and >0C00->0FFF, take 6 clocks and their one
    // memory cycle and do nothing else (Table 3).
    private void Undefined() => Internal(1);

    // §3.5.1: A, AB, C, CB, S, SB, SOC, SOCB, SZC, SZCB, MOV and MOVB.
    private void ExecuteDualOperand(ushort opcode)
    {
        bool isByte = (opcode & 0x1000) != 0;
        int operation = opcode >> 13;

        ushort sourceAddress = Address((opcode >> 4) & 3, opcode & 0xF, isByte);
        ushort source = ReadOperand(sourceAddress, isByte);
        Internal(1);
        ushort destinationAddress = Address((opcode >> 10) & 3, (opcode >> 6) & 0xF, isByte);

        if (operation == 0b100)
        {
            // C and CB read the destination only to compare it.
            ushort compared = ReadOperand(destinationAddress, isByte);
            Internal(2);
            Compare(source, compared, isByte);
            if (isByte)
            {
                SetParity((byte)source);
            }

            return;
        }

        Tms9900BusAccess access = OperandAccess(destinationAddress, isByte);
        ushort word = ReadWord(destinationAddress, access | Tms9900BusAccess.ReadBeforeWrite);
        Internal(1);
        ushort destination = Operand(word, destinationAddress, isByte);
        ushort result;
        switch (operation)
        {
            case 0b010:
                // SZC: the destination's bits where the source has ones are cleared.
                result = (ushort)(destination & ~source);
                SetCompareToZero(result, isByte);
                break;
            case 0b011:
                // S: the destination less the source.
                result = Subtract(destination, source, isByte);
                break;
            case 0b101:
                result = Add(destination, source, isByte);
                break;
            case 0b110:
                // MOV: the status describes the moved value; MOVB's parity is the source byte's, which is the result.
                result = source;
                SetCompareToZero(result, isByte);
                break;
            default:
                // SOC: the destination's bits where the source has ones are set.
                result = (ushort)(destination | source);
                SetCompareToZero(result, isByte);
                break;
        }

        if (isByte)
        {
            SetParity((byte)result);
        }

        WriteWord(destinationAddress, Merge(word, destinationAddress, result, isByte), access);
    }

    // §3.5.2, §3.5.3 and §3.5.5: COC, CZC, XOR, XOP, LDCR, STCR, MPY and DIV, each with a general source and a
    // workspace register, a count or (for XOP) the operation's number in bits 6-9.
    private void ExecuteFormatThree(ushort opcode)
    {
        int field = (opcode >> 6) & 0xF;
        int sourceMode = (opcode >> 4) & 3;
        int sourceRegister = opcode & 0xF;
        switch ((opcode >> 10) & 7)
        {
            case 0b000:
            {
                // COC: equal when the destination has ones wherever the source does.
                ushort source = ReadWord(Address(sourceMode, sourceRegister, isByte: false));
                Internal(1);
                ushort destination = ReadRegister(field);
                Internal(2);
                SetEqual((source & ~destination) == 0);
                break;
            }

            case 0b001:
            {
                // CZC: equal when the destination has zeros wherever the source has ones.
                ushort source = ReadWord(Address(sourceMode, sourceRegister, isByte: false));
                Internal(1);
                ushort destination = ReadRegister(field);
                Internal(2);
                SetEqual((source & destination) == 0);
                break;
            }

            case 0b010:
            {
                ushort source = ReadWord(Address(sourceMode, sourceRegister, isByte: false));
                Internal(1);
                ushort result = (ushort)(ReadRegister(field, Tms9900BusAccess.ReadBeforeWrite) ^ source);
                Internal(1);
                SetCompareToZero(result, isByte: false);
                WriteRegister(field, result);
                break;
            }

            case 0b011:
                ExtendedOperation(field, sourceMode, sourceRegister);
                break;
            case 0b100:
                LoadCru(field, sourceMode, sourceRegister);
                break;
            case 0b101:
                StoreCru(field, sourceMode, sourceRegister);
                break;
            case 0b110:
            {
                // MPY: the unsigned 32-bit product in D (high) and D+1 (low); D+1 of R15 is the word after the
                // workspace. No status bits.
                ushort source = ReadWord(Address(sourceMode, sourceRegister, isByte: false));
                Internal(1);
                uint product = (uint)ReadRegister(field, Tms9900BusAccess.ReadBeforeWrite) * source;

                // The two cycles before the multiply, and its 16.
                Internal(18);
                WriteRegister(field, (ushort)(product >> 16));
                Internal(1);
                WriteRegister(field + 1, (ushort)product);
                break;
            }

            default:
                Divide(field, sourceMode, sourceRegister);
                break;
        }
    }

    // DIV: when the divisor is no more than D, the quotient would not fit, so only ST4 is set (16 clocks, 3 memory
    // cycles); otherwise D:D+1 over the divisor leaves the quotient in D and the remainder in D+1 (92-124 clocks, 6
    // cycles; Table 3).
    private void Divide(int register, int sourceMode, int sourceRegister)
    {
        ushort divisor = ReadWord(Address(sourceMode, sourceRegister, isByte: false));
        Internal(1);
        ushort high = ReadRegister(register, Tms9900BusAccess.ReadBeforeWrite);
        Internal(2);
        if (divisor <= high)
        {
            // [MC] ends here, at 14 clocks; Table 3's 16 decide.
            Internal(1);
            _st |= Overflow;
            return;
        }

        ushort low = ReadRegister(register + 1, Tms9900BusAccess.ReadBeforeWrite);
        uint dividend = ((uint)high << 16) | low;
        Internal(3 + DivideCycles);
        _st &= unchecked((ushort)~Overflow);
        WriteRegister(register, (ushort)(dividend / divisor));
        Internal(1);
        WriteRegister(register + 1, (ushort)(dividend % divisor));
    }

    // The divide sequence is 32 to 48 machine cycles, "data dependent" ([MC]; Table 3's 92 to 124 clocks, "dependent
    // upon the partial quotient after each clock cycle"), without the rule; this takes the middle of the range. MAME's
    // BSD-3 core has a heuristic of its own, which doesn't settle it.
    private const int DivideCycles = 40;

    // §3.5.3: XOP's source address goes to the new R11, ST6 is set, and interrupts are not tested after it.
    private void ExtendedOperation(int number, int sourceMode, int sourceRegister)
    {
        ushort sourceAddress = Address(sourceMode, sourceRegister, isByte: false);
        ReadWord(sourceAddress);
        Internal(3);
        ushort vector = (ushort)(XopVectors + (number * 4));
        ushort workspace = ReadWord(vector);
        Internal(1);
        WriteWord((ushort)(workspace + 22), sourceAddress);
        SwitchContext(workspace, (ushort)(vector + 2));
        _st |= Tms9900Status.ExtendedOperation;
        _check = Tms9900Check.Load;
    }

    // §2.5, §3.5.5: LDCR sends the source's low bits, least significant first, to ascending CRU bits from R12's
    // base. A count of 0 sends 16; up to 8 bits come from a byte.
    private void LoadCru(int count, int sourceMode, int sourceRegister)
    {
        int bits = count == 0 ? 16 : count;
        bool isByte = bits <= 8;
        ushort value = ReadOperand(Address(sourceMode, sourceRegister, isByte), isByte);
        Internal(4);
        ushort bit = CruBase(ReadRegister(12));
        Internal(1);
        SetCompareToZero(value, isByte);
        if (isByte)
        {
            SetParity((byte)value);
        }

        for (int i = 0; i < bits; i++)
        {
            WriteCru((ushort)((bit + i) & 0xFFF), ((value >> i) & 1) != 0);
        }

        Internal(1);
    }

    // §2.5, §3.5.5: STCR reads ascending CRU bits from R12's base into the destination, right-justified with the
    // unfilled bits cleared; up to 8 bits go to a byte, whose other byte is kept. The destination is read first.
    private void StoreCru(int count, int sourceMode, int sourceRegister)
    {
        int bits = count == 0 ? 16 : count;
        bool isByte = bits <= 8;
        ushort address = Address(sourceMode, sourceRegister, isByte);
        Tms9900BusAccess access = OperandAccess(address, isByte);
        ushort word = ReadWord(address, access | Tms9900BusAccess.ReadBeforeWrite);
        Internal(1);
        ushort bit = CruBase(ReadRegister(12));
        Internal(2);
        ushort value = 0;
        for (int i = 0; i < bits; i++)
        {
            if (ReadCru((ushort)((bit + i) & 0xFFF)))
            {
                value |= (ushort)(1 << i);
            }
        }

        SetCompareToZero(value, isByte);
        if (isByte)
        {
            SetParity((byte)value);
        }

        // The shifts that right-justify a byte or a word, one for each bit short of it and one for a full one, between the
        // two cycles before and the three after. That is Table 3's clocks; [MC]'s formulas give 7 - C cycles for a byte,
        // which is -1 for eight bits, and none for a full word.
        int shifts = Math.Max(1, (isByte ? 8 : 16) - bits);
        Internal(5 + shifts);
        WriteWord(address, Merge(word, address, value, isByte), access);
    }

    // §2.4, §3.2.8: the CRU base is R12's bits 3-14.
    private static ushort CruBase(ushort r12) => (ushort)((r12 >> 1) & 0xFFF);

    // The jumps (§3.5.7), then SBO, SBZ and TB (§3.5.6).
    private void ExecuteJumpOrCruBit(ushort opcode)
    {
        int displacement = (sbyte)(byte)opcode;
        int operation = (opcode >> 8) & 0xF;
        if (operation >= 0xD)
        {
            Internal(1);
            ushort bit = (ushort)((CruBase(ReadRegister(12)) + displacement) & 0xFFF);
            Internal(1);
            switch (operation)
            {
                case 0xD:
                    WriteCru(bit, value: true);
                    break;
                case 0xE:
                    WriteCru(bit, value: false);
                    break;
                default:
                    SetEqual(ReadCru(bit));
                    break;
            }

            return;
        }

        bool greater = (_st & LogicalGreater) != 0;
        bool arithmetic = (_st & ArithmeticGreater) != 0;
        bool equal = (_st & Equal) != 0;
        bool taken = operation switch
        {
            0x0 => true,                                    // JMP
            0x1 => !arithmetic && !equal,                   // JLT
            0x2 => !greater || equal,                       // JLE
            0x3 => equal,                                   // JEQ
            0x4 => greater || equal,                        // JHE
            0x5 => arithmetic,                              // JGT
            0x6 => !equal,                                  // JNE
            0x7 => (_st & Carry) == 0,                      // JNC
            0x8 => (_st & Carry) != 0,                      // JOC
            0x9 => (_st & Overflow) == 0,                   // JNO
            0xA => !greater && !equal,                      // JL
            0xB => greater && !equal,                       // JH
            _ => (_st & OddParity) != 0                     // JOP
        };

        if (taken)
        {
            Internal(3);
            _pc = (ushort)(_pc + (displacement * 2));
        }
        else
        {
            Internal(2);
        }
    }

    // §3.5.8: SLA, SRA, SRC and SRL. A count of 0 takes R0's bits 12-15, and 0 there shifts 16.
    private void ExecuteShift(ushort opcode)
    {
        int count = (opcode >> 4) & 0xF;
        int register = opcode & 0xF;
        ushort value = ReadRegister(register, Tms9900BusAccess.ReadBeforeWrite);
        Internal(1);
        if (count == 0)
        {
            Internal(1);
            count = ReadRegister(0) & 0xF;
            if (count == 0)
            {
                count = 16;
            }

            Internal(2);
        }

        Internal(count);
        bool carry = false;
        bool overflow = false;
        for (int i = 0; i < count; i++)
        {
            switch ((opcode >> 8) & 3)
            {
                case 0:
                    // SRA keeps the sign.
                    carry = (value & 1) != 0;
                    value = (ushort)((value >> 1) | (value & 0x8000));
                    break;
                case 1:
                    // SRL.
                    carry = (value & 1) != 0;
                    value >>= 1;
                    break;
                case 2:
                    // SLA: overflow if the most significant bit changes at any point.
                    carry = (value & 0x8000) != 0;
                    value <<= 1;
                    overflow |= carry != ((value & 0x8000) != 0);
                    break;
                default:
                    // SRC rotates the bit shifted out into the most significant bit.
                    carry = (value & 1) != 0;
                    value = (ushort)((value >> 1) | (carry ? 0x8000 : 0));
                    break;
            }
        }

        SetCompareToZero(value, isByte: false);
        _st = (ushort)((_st & ~Carry) | (carry ? Carry : 0));
        if (((opcode >> 8) & 3) == 2)
        {
            _st = (ushort)((_st & ~Overflow) | (overflow ? Overflow : 0));
        }

        WriteRegister(register, value);
        Internal(1);
    }

    // §3.5.4: the single operand instructions, >0400->077F.
    private void ExecuteSingleOperand(ushort opcode)
    {
        int mode = (opcode >> 4) & 3;
        int register = opcode & 0xF;
        switch ((opcode >> 6) & 0xF)
        {
            case 0x0:
            {
                // BLWP: the new WP and PC from the source's two words; interrupts are not tested after it.
                ushort address = Address(mode, register, isByte: false);
                ushort workspace = ReadWord(address);
                Internal(1);
                SwitchContext(workspace, (ushort)(address + 2));
                _check = Tms9900Check.Load;
                break;
            }

            case 0x1:
            {
                // B reads its operand and branches to its address.
                ushort address = Address(mode, register, isByte: false);
                ReadWord(address);
                Internal(1);
                _pc = address;
                break;
            }

            case 0x2:
            {
                // X: the word at the source runs as an instruction, without IAQ; its operand words come from the PC.
                // X's 8 clocks and 2 memory cycles add to that instruction's, less its acquisition and decoding.
                ushort instruction = ReadWord(Address(mode, register, isByte: false));
                Internal(1);
                Execute(instruction);
                break;
            }

            case 0x3:
                ModifyOperand(mode, register, static (_, _) => 0);
                break;
            case 0x4:
            {
                // NEG: 0 less the operand. [MC] gives it INC's 10 clocks; Table 3's 12 decide.
                ushort address = Address(mode, register, isByte: false);
                ushort value = ReadWord(address, Tms9900BusAccess.ReadBeforeWrite);
                Internal(2);
                WriteWord(address, Subtract(0, value, isByte: false));
                break;
            }

            case 0x5:
                ModifyOperand(mode, register, static (processor, value) => processor.Invert(value));
                break;
            case 0x6:
                ModifyOperand(mode, register, static (processor, value) => processor.Add(value, 1, isByte: false));
                break;
            case 0x7:
                ModifyOperand(mode, register, static (processor, value) => processor.Add(value, 2, isByte: false));
                break;
            case 0x8:
                ModifyOperand(mode, register, static (cpu, value) => cpu.Add(value, 0xFFFF, isByte: false));
                break;
            case 0x9:
                ModifyOperand(mode, register, static (cpu, value) => cpu.Add(value, 0xFFFE, isByte: false));
                break;
            case 0xA:
            {
                // BL reads its operand, saves the return address in R11 and branches.
                ushort address = Address(mode, register, isByte: false);
                ReadWord(address);
                Internal(2);
                WriteRegister(11, _pc);
                _pc = address;
                break;
            }

            case 0xB:
                ModifyOperand(mode, register, static (_, value) => (ushort)((value << 8) | (value >> 8)));
                break;
            case 0xC:
                ModifyOperand(mode, register, static (_, _) => 0xFFFF);
                break;
            default:
                AbsoluteValue(mode, register);
                break;
        }
    }

    private ushort Invert(ushort value)
    {
        ushort result = (ushort)~value;
        SetCompareToZero(result, isByte: false);
        return result;
    }

    // CLR, SETO, INV, INC, INCT, DEC, DECT and SWPB: read the operand, then write the result.
    private void ModifyOperand(
        int mode,
        int register,
        Func<Tms9900Processor<TBus>, ushort, ushort> operation)
    {
        ushort address = Address(mode, register, isByte: false);
        ushort value = ReadWord(address, Tms9900BusAccess.ReadBeforeWrite);
        Internal(1);
        WriteWord(address, operation(this, value));
    }

    // ABS compares the operand to zero and negates it only when negative: 12 clocks and 2 cycles when it is not,
    // 14 and 3 when it is (Table 3). Carry is never set, as no negation of a negative value carries; overflow only
    // for >8000.
    private void AbsoluteValue(int mode, int register)
    {
        ushort address = Address(mode, register, isByte: false);
        ushort value = ReadWord(address, Tms9900BusAccess.ReadBeforeWrite);
        SetCompareToZero(value, isByte: false);
        _st = (ushort)((_st & ~(Carry | Overflow)) | (value == 0x8000 ? Overflow : 0));
        Internal(3);
        if ((value & 0x8000) == 0) { return; }
        WriteWord(address, (ushort)-value);
    }

    // §3.5.9-3.5.13: >0200->03FF, the immediate, internal register, RTWP and external instructions.
    private void ExecuteImmediateOrControl(ushort opcode)
    {
        int register = opcode & 0xF;
        switch ((opcode >> 5) & 0xF)
        {
            case 0x0:
            {
                // LI writes the register without reading it (3 memory cycles, Table 3).
                Internal(1);
                ushort value = FetchOperand();
                SetCompareToZero(value, isByte: false);
                Internal(1);
                WriteRegister(register, value);
                break;
            }

            case 0x1:
            {
                (ushort augend, ushort value) = ReadImmediateOperands(register);
                WriteRegister(register, Add(augend, value, isByte: false));
                break;
            }

            case 0x2:
            {
                (ushort operand, ushort value) = ReadImmediateOperands(register);
                ushort result = (ushort)(operand & value);
                SetCompareToZero(result, isByte: false);
                WriteRegister(register, result);
                break;
            }

            case 0x3:
            {
                (ushort operand, ushort value) = ReadImmediateOperands(register);
                ushort result = (ushort)(operand | value);
                SetCompareToZero(result, isByte: false);
                WriteRegister(register, result);
                break;
            }

            case 0x4:
            {
                // CI compares the register to the immediate.
                ushort compared = ReadRegister(register);
                Internal(1);
                ushort value = FetchOperand();
                Internal(2);
                Compare(compared, value, isByte: false);
                break;
            }

            case 0x5:
                // STWP and STST write without reading (2 memory cycles).
                Internal(1);
                WriteRegister(register, _wp);
                break;
            case 0x6:
                Internal(1);
                WriteRegister(register, _st);
                break;
            case 0x7:
                Internal(1);
                _wp = FetchOperand();
                Internal(1);
                break;
            case 0x8:
                // [MC] gives 14 clocks; Table 3's 16 decide.
                Internal(1);
                _st = (ushort)((_st & ~InterruptMask) | (FetchOperand() & InterruptMask));
                Internal(4);
                break;
            case 0x9:
                Undefined();
                break;
            case 0xA:
                // IDLE.
                External(Tms9900ExternalInstruction.Idle);
                _idle = true;
                break;
            case 0xB:
                // RSET clears the interrupt mask.
                External(Tms9900ExternalInstruction.Reset);
                _st &= unchecked((ushort)~InterruptMask);
                break;
            case 0xC:
            {
                // RTWP: ST, PC and WP from R15, R14 and R13.
                Internal(1);
                ushort status = ReadRegister(15);
                ushort counter = ReadRegister(14);
                ushort workspace = ReadRegister(13);
                Internal(1);
                _st = (ushort)(status & Implemented);
                _pc = counter;
                _wp = workspace;
                break;
            }

            case 0xD:
                External(Tms9900ExternalInstruction.ClockOn);
                break;
            case 0xE:
                External(Tms9900ExternalInstruction.ClockOff);
                break;
            default:
                External(Tms9900ExternalInstruction.LoadOrRestart);
                break;
        }
    }

    // AI, ANDI and ORI: the register, then the immediate straight after it.
    private (ushort Operand, ushort Value) ReadImmediateOperands(int register)
    {
        Internal(1);
        ushort operand = ReadRegister(register, Tms9900BusAccess.ReadBeforeWrite);
        ushort value = FetchOperand();
        Internal(1);
        return (operand, value);
    }

    // An external instruction's cycles: its CRUCLK pulse is in the second clock of the fourth.
    private void External(Tms9900ExternalInstruction instruction)
    {
        Internal(1);
        _clocks++;
        _bus.External(instruction);
        _clocks++;
        Internal(2);
    }

    // §3.2, §3.5.1 and [MC]'s data derivation sequences: an operand's effective address, all but the operand's own
    // cycle, with the clocks of tables A and B (§3.6). An indexed address's register is read before its word, and an
    // auto-increment register is written back before its operand is read. Auto-increment adds 1 for a byte and 2 for a
    // word, which takes a machine cycle more.
    private ushort Address(int mode, int register, bool isByte)
    {
        switch (mode)
        {
            case 0:
                return RegisterAddress(register);
            case 1:
            {
                ushort address = ReadRegister(register);
                Internal(1);
                return address;
            }

            case 2:
            {
                ushort index = 0;
                if (register == 0)
                {
                    Internal(2);
                }
                else
                {
                    index = ReadRegister(register);
                    Internal(1);
                }

                ushort address = (ushort)(FetchOperand() + index);
                Internal(1);
                return address;
            }

            default:
            {
                ushort address = ReadRegister(register);
                Internal(isByte ? 1 : 2);
                WriteRegister(register, (ushort)(address + (isByte ? 1 : 2)));
                return address;
            }
        }
    }

    private ushort ReadOperand(ushort address, bool isByte) =>
        Operand(ReadWord(address, OperandAccess(address, isByte)), address, isByte);

    // Which byte of its word an operand is, for the bus.
    private static Tms9900BusAccess OperandAccess(ushort address, bool isByte) =>
        !isByte ? Tms9900BusAccess.None : (address & 1) == 0 ? Tms9900BusAccess.EvenByte : Tms9900BusAccess.OddByte;

    // A byte operand is the even (most significant) or odd byte of its word; a workspace register's is its even
    // byte, as its address is always even (§3.5.1 note 1).
    private static ushort Operand(ushort word, ushort address, bool isByte) =>
        !isByte ? word : (address & 1) == 0 ? (ushort)(word >> 8) : (byte)word;

    private static ushort Merge(ushort word, ushort address, ushort value, bool isByte)
    {
        if (!isByte)
        {
            return value;
        }

        return (address & 1) == 0 ? (ushort)((word & 0x00FF) | (value << 8)) : (ushort)((word & 0xFF00) | (byte)value);
    }
}
