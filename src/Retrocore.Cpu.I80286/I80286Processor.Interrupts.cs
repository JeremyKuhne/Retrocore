// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    // INT, INT3 and INTO.
    private void RaiseInterrupt(byte vector, int clocks)
    {
        if (IsProtected)
        {
            EnterProtected(vector, NoError);
        }
        else if (Pause(clocks))
        {
            EnterReal(vector);
        }
    }

    // Enters the handler of an exception or a hardware interrupt.
    private void EnterInterrupt()
    {
        _state.FetchStopped = true;
        _state.DecodeStopped = true;
        byte vector = _state.Vector;

        // LOCK stays in force from BOUND to its interrupt, and from an instruction that is too long.
        _locked = (vector == 5 || _state.Instruction.Overruns)
            && _state.Source == I80286InterruptSource.Exception
            && (_state.Instruction.Prefixes & I80286Prefixes.Lock) != 0;

        if (_state.Source == I80286InterruptSource.Maskable)
        {
            // Two acknowledge cycles with three idle clocks between them and five after, the first locked to the second
            // (80286 Hardware Reference Manual, "Interrupt Acknowledge Cycles").
            int step = _step;
            if (!Post(I80286BusCycle.InterruptAcknowledge, 0, word: false, locks: I80286Lock.Automatic, isRead: true)
                || !Take(step, out _)
                || !Pause(1))
            {
                return;
            }

            step = _step;
            if (!Post(I80286BusCycle.InterruptAcknowledge, 0, word: false, isRead: true)
                || !Take(step, out ushort acknowledged)
                || !Pause(3))
            {
                return;
            }

            vector = (byte)acknowledged;
        }

        if (IsProtected)
        {
            EnterProtected(vector, _state.HasErrorCode ? _state.ErrorCode : NoError);
        }
        else
        {
            EnterReal(vector);
        }
    }

    // Real mode's vectors are far pointers at the address IDTR gives (80286 Programmer's Reference Manual, section 5.2).
    private void EnterReal(byte vector)
    {
        if (vector * 4 + 3 > _state.Registers.InterruptTable.Limit)
        {
            Fault(DoubleFault);
            return;
        }

        uint entry = _state.Registers.InterruptTable.Base + (uint)vector * 4;
        ushort next = _state.Registers.IP;
        if (!Push(PackedFlags, I80286Lock.Continues)
            || (_state.Source == I80286InterruptSource.Exception && vector == 5 && !Pause(3))
            || !Push(_state.Registers.Segments[CS].Selector, I80286Lock.Continues)
            || !Push(next, I80286Lock.Continues)
            || !PostRead(entry & AddressMask, word: true, out int first, I80286Lock.Continues)
            || !PostRead(entry + 2 & AddressMask, word: true, out int second, I80286Lock.Ends)
            || !Take(first, out ushort offset)
            || !Take(second, out ushort selector)
            || !Pause(2))
        {
            return;
        }

        _state.Registers.Flags &= ~(I80286Flags.Trap | I80286Flags.InterruptEnable);
        _state.Registers.Segments[CS] = RealSegment(selector);
        Jump(offset);
    }
}
