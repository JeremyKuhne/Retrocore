// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    private const byte IllegalInstructionVector = 4;
    private const byte TrapOnOverflowVector = 7;
    private const byte PrivilegeViolationVector = 8;
    private const byte LineAVector = 10;
    private const byte LineFVector = 11;
    private const byte TrapVector = 32;

    // ANDI, ORI and EORI to CCR or SR.
    private bool StatusImmediate(ushort opcode)
    {
        int operation;
        switch (opcode)
        {
            case 0x003C:
            case 0x007C:
                operation = 1;
                break;
            case 0x023C:
            case 0x027C:
                operation = 0;
                break;
            case 0x0A3C:
            case 0x0A7C:
                operation = 2;
                break;
            default:
                return false;
        }

        bool whole = (opcode & 0x40) != 0;
        if (whole && PrivilegeViolation()) { return true; }

        ReadOperand(Immediate, 0, Word);
        Act(M68000Action.LatchSource);
        Act(M68000Action.ApplyToStatus, operation, whole ? 1 : 0);
        Idle(8);
        Refill();
        return true;
    }

    // The system control instructions in line 4: RESET, STOP, RTE, TRAPV, RTR, TRAP, MOVE USP, MOVE to and from SR,
    // MOVE to CCR, TAS and ILLEGAL.
    private bool SystemControl(ushort opcode)
    {
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        switch (opcode)
        {
            case 0x4AFC:
                Exception(IllegalInstructionVector, atOpcode: true);
                return true;
            case 0x4E70:
                // RESET: 128 idle clocks, then the prefetch, so 132 in all, or a 68008's 136. The RESET line is low for
                // 124 of the idle ones; the manual doesn't say which, so the first are taken.
                if (PrivilegeViolation()) { return true; }

                Idle(124);
                Act(M68000Action.ResetDevices);
                Idle(4);
                Emit(M68000MicroKind.PrefetchLast);
                return true;
            case 0x4E72:
                // STOP: the new status, then no more fetches until an interrupt, a trace or a reset.
                if (PrivilegeViolation()) { return true; }

                Act(M68000Action.TakeExtension);
                Act(M68000Action.LoadImmediate, second: Word);
                Act(M68000Action.LatchSource);
                Act(M68000Action.ApplyToStatus, 3, 1);
                Act(M68000Action.Stop);
                Idle(4);
                return true;
            case 0x4E73:
                if (PrivilegeViolation()) { return true; }

                Return(status: true);
                return true;
            case 0x4E76:
                // TRAPV traps on V with no idle: supervisor mode, then the prefetch's second word, then the frame.
                _cacheable = false;
                if ((_status & Overflow) != 0)
                {
                    Trap(TrapOnOverflowVector, prefetchFirst: true);
                }
                else
                {
                    Emit(M68000MicroKind.PrefetchLast);
                }

                return true;
            case 0x4E77:
                Return(status: false);
                return true;
        }

        switch (opcode & 0xFFF0)
        {
            case 0x4E40:
                Exception(TrapVector + (opcode & 15), atOpcode: false);
                return true;
            case 0x4E60:
                if (PrivilegeViolation()) { return true; }

                Act((opcode & 8) == 0 ? M68000Action.ToUserStack : M68000Action.FromUserStack, 8 + register);
                Emit(M68000MicroKind.PrefetchLast);
                return true;
        }

        switch (opcode & 0xFFC0)
        {
            case 0x40C0:
                // MOVE from SR, which the 68000 lets user code run.
                if (!IsDataAlterable(mode)) { return false; }

                if (mode == DataDirect)
                {
                    Act(M68000Action.LoadStatus);
                    Act(M68000Action.StoreData, register, Word);
                    Emit(M68000MicroKind.PrefetchLast);
                    Idle(2);
                }
                else
                {
                    ReadModifyWrite(mode, register, Word, prior: 0, M68000Action.LoadStatus, 0, write: true);
                }

                return true;
            case 0x44C0:
            case 0x46C0:
                if (mode == AddressDirect || mode > Immediate) { return false; }

                bool whole = (opcode & 0x200) != 0;
                if (whole && PrivilegeViolation()) { return true; }

                ReadOperand(mode, register, Word);
                Act(M68000Action.LatchSource);
                Act(M68000Action.ApplyToStatus, 3, whole ? 1 : 0);
                Idle(4);
                Refill();
                return true;
            case 0x4AC0:
                if (!IsDataAlterable(mode)) { return false; }

                TestAndSet(mode, register);
                return true;
        }

        return false;
    }

    // TAS: N and Z from the byte, V and C clear, then bit 7 set; a memory operand is read, then written back before
    // the last prefetch, in one read-modify-write cycle that the bus sees as such.
    private void TestAndSet(int mode, int register)
    {
        if (mode == DataDirect)
        {
            Act(M68000Action.LoadRegister, register);
            Act(M68000Action.TestAndSet);
            Act(M68000Action.StoreData, register, Byte);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        FaultBeforeRead(mode, Byte, prior: 0);
        if (mode == Predecrement) { Idle(2); }
        EffectiveAddress(mode, register, Byte);
        Emit(M68000MicroKind.Read, access: M68000Access.Byte | M68000Access.Locked);
        Act(M68000Action.TestAndSet);
        Idle(2);
        Emit(M68000MicroKind.Write, access: M68000Access.Byte | M68000Access.Locked);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // RTE pops the status register and the program counter; RTR pops the condition codes and the program counter.
    private void Return(bool status)
    {
        Act(M68000Action.AddressRegister, 15);
        Emit(M68000MicroKind.Read);
        Act(M68000Action.LatchSource);
        Act(M68000Action.StepAddress, 2);
        ReadMemory(Long, 0);
        Act(M68000Action.Increment, 15, Long);
        Act(M68000Action.Increment, 15, Word);
        Act(M68000Action.ApplyToStatus, 3, status ? 1 : 0);
        Act(M68000Action.DataToAddress);
        Act(M68000Action.Jump);
        Emit(M68000MicroKind.Prefetch);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // After the status register changes, the 68000 fetches again from the end of the instruction.
    private void Refill()
    {
        Act(M68000Action.Refetch);
        Emit(M68000MicroKind.Prefetch);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // A privileged instruction in user mode takes the privilege violation instead.
    private bool PrivilegeViolation()
    {
        _cacheable = false;
        if ((_status & Supervisor) != 0)
        {
            return false;
        }

        Exception(PrivilegeViolationVector, atOpcode: true);
        return true;
    }

    // An illegal or unimplemented opcode, or a line A or line F one: the opcode's own address is stacked.
    private void Illegal(ushort opcode)
    {
        Exception(
            (opcode >> 12) switch
            {
                0xA => LineAVector,
                0xF => LineFVector,
                _ => IllegalInstructionVector
            },
            atOpcode: true);
    }

    // A group 1 or 2 exception that an instruction raises: four clocks, then the frame.
    private void Exception(int vector, bool atOpcode)
    {
        Idle(4);
        Trap(vector, atOpcode);
    }
}
