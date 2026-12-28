// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    private void ExecuteString(byte opcode)
    {
        bool word = (opcode & 1) != 0;
        bool port = opcode < 0x70;
        if (port && !CheckIoPrivilege()) { return; }
        int operation = opcode & 0xFE;
        if ((_state.Instruction.Prefixes & (I80286Prefixes.Repeat | I80286Prefixes.RepeatNotEqual)) == 0)
        {
            RunString(operation, word, repeats: false);
            return;
        }

        ref ushort count = ref _state.Registers.Words[CX];
        if (_state.Stage != Repeating)
        {
            // What a repeated instruction does before its first element.
            if (count == 0)
            {
                Finish(operation switch { 0xAA => 6, 0xAC or 0xA6 or 0xAE => 5, _ => 7 });
                return;
            }

            if (!Pause(operation is 0xAC or 0xA6 or 0xAE ? 3 : 4)) { return; }
        }

        while (RunString(operation, word, repeats: true))
        {
            count--;
            bool compares = operation is 0xA6 or 0xAE;
            bool goesOn = !compares
                || (_state.Registers.Flags & I80286Flags.Zero)
                    != 0
                    == ((_state.Instruction.Prefixes & I80286Prefixes.Repeat) != 0);

            // Possible follow-up: SPK286 (section 7) has an interrupt or a trap that waits when CX reaches 0 return to the
            // first prefix, where the instruction runs again and does nothing. It doesn't say this was measured.
            if (count == 0 || !goesOn)
            {
                Finish(operation switch { 0xAC => 2, 0xA6 => 5, 0xAE => 6, 0xAA => 4, _ => 3 });
                return;
            }

            if (!Repeat(operation switch { 0xAA => 3, 0xAC => 0, 0xA6 => 3, 0xAE => 4, _ => 2 })) { return; }
        }
    }

    // Handles one element, and reports whether it is done.
    private bool RunString(int operation, bool word, bool repeats)
    {
        ref I80286WordRegisters words = ref _state.Registers.Words;
        ushort source = words[SI];
        ushort destination = words[DI];
        ushort port = words[DX];
        bool isLast = !repeats || words[CX] == 1;
        I80286Lock last = isLast ? I80286Lock.Ends : I80286Lock.Continues;
        ushort value = 0;
        switch (operation)
        {
            case 0xA4:
                // Repeated, the data goes from one place to the other without stopping in the processor.
                if (!CheckString(DataSegment, SI, word, writes: false, repeats, 1)
                    || !(repeats
                        ? PostLatchedRead(DataSegment, source, word, I80286Lock.Continues) && Pause(2)
                        : ReadSegment(DataSegment, source, word, out value, I80286Lock.Continues))
                    || !CheckString(ES, DI, word, writes: true, repeats, 2)
                    || !WriteSegment(ES, destination, word, value, last, latched: repeats)
                    || (repeats && isLast && !Settle(0)))
                {
                    return false;
                }

                Finish(3);
                return true;
            case 0x6C:
                int read = _step;
                if (!Post(I80286BusCycle.IoRead, port, word, locks: I80286Lock.Continues, isRead: !repeats)
                    || !(repeats ? Pause(2) : Take(read, out value))
                    || !CheckString(ES, DI, word, writes: true, repeats, 2)
                    || !WriteSegment(ES, destination, word, value, last, latched: repeats)
                    || (repeats && isLast && !Settle(0)))
                {
                    return false;
                }

                Finish(3);
                return true;
            case 0x6E:
                if (!CheckString(DataSegment, SI, word, writes: false, repeats, 1)
                    || !PostLatchedRead(DataSegment, source, word, I80286Lock.Continues)
                    || !Pause(2)
                    || !Post(I80286BusCycle.IoWrite, port, word, latched: true, locks: last)
                    || (isLast && !Settle(0)))
                {
                    return false;
                }

                Finish(2);
                return true;
            case 0xA6:
                if (!CheckString(ES, DI, word, writes: false, repeats, 0)
                    || !PostSegmentRead(ES, destination, word, out int second, I80286Lock.Continues)
                    || !CheckString(DataSegment, SI, word, writes: false, repeats, 1)
                    || !PostSegmentRead(DataSegment, source, word, out int first, I80286Lock.Ends)
                    || !Take(second, out ushort right)
                    || !Take(first, out ushort left))
                {
                    return false;
                }

                Alu(Compare, left, right, word);
                Finish(2);
                return true;
            case 0xAA:
                if (!CheckString(ES, DI, word, writes: true, repeats, 2)
                    || !WriteSegment(ES, destination, word, words[AX]))
                {
                    return false;
                }

                Finish(3);
                return true;
            case 0xAC:
                if (!CheckString(DataSegment, SI, word, writes: false, repeats, 1)
                    || !ReadSegment(DataSegment, source, word, out value))
                {
                    return false;
                }

                SetRegister(AX, word, value);
                Finish(1);
                return true;
            default:
                if (!CheckString(ES, DI, word, writes: false, repeats, 1)
                    || !ReadSegment(ES, destination, word, out value))
                {
                    return false;
                }

                Alu(Compare, words[AX], value, word);
                Finish(3);
                return true;
        }
    }

    // Checks an element's place, and moves SI or DI past it. In real mode the captures show that an element a word
    // at $FFFF stops leaves the pointers moved, CX counted down and the time later when the instruction repeats; in
    // protected mode this core follows the Programmer's Reference Manual, which calls these faults restartable (section
    // 9.6).
    private bool CheckString(int segment, int pointer, bool word, bool writes, bool repeats, int counted)
    {
        ref I80286WordRegisters words = ref _state.Registers.Words;
        ushort offset = words[pointer];
        bool down = (_state.Registers.Flags & I80286Flags.Direction) != 0;
        words[pointer] = (ushort)(offset + (word ? 2 : 1) * (down ? -1 : 1));
        if (CheckAccess(segment, offset, word, writes)) { return true; }
        if (_faulted && !IsProtected)
        {
            if (repeats)
            {
                words[CX] -= (ushort)counted;
                _faultClocks += 3;
            }

            _state.Checkpoint.Words = words;
        }

        return false;
    }
}
