// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    // A step of an instruction that repeats has been taken, and the next one starts afresh.
    private const byte Repeating = 1;

    private void ExecuteString(byte opcode)
    {
        bool word = (opcode & 1) != 0;
        int operation = opcode & 0xFE;
        I80186Prefixes repeat = _state.Instruction.Prefixes & (I80186Prefixes.Repeat | I80186Prefixes.RepeatNotEqual);
        if (repeat == I80186Prefixes.None)
        {
            if (MoveElement(operation, word))
            {
                Finish(operation switch { 0xA6 => 22, 0xAE => 15, 0xAC => 12, 0xAA => 10, _ => 14 });
            }

            return;
        }

        ref ushort count = ref _state.Registers.Words[CX];
        bool compares = operation is 0xA6 or 0xAE;
        if (_state.Stage != Repeating)
        {
            // The clocks before the first element, of which the prefix has taken its own already.
            int clocks = (operation switch { 0xA6 or 0xAE => 5, 0xAC or 0xAA => 6, _ => 8 }) - PrefixClocks;
            if (count == 0)
            {
                Finish(clocks);
                return;
            }

            if (!SpendTo(clocks, needsBus: true)) { return; }
        }

        do
        {
            _state.Registers.IP = _state.Instruction.Next;
            int start = _spent;
            if (!MoveElement(operation, word)) { return; }
            count--;
            int clocks = operation switch { 0xA6 => 22, 0xAE => 15, 0xAC => 11, 0xAA => 9, _ => 8 };
            if (!SpendTo(start + clocks, needsBus: count != 0)) { return; }

            bool goesOn = !compares
                || (_state.Registers.Flags & I8086Flags.Zero) != 0 == (repeat == I80186Prefixes.Repeat);

            if (count == 0 || !goesOn)
            {
                Finish(_spent);
                return;
            }
        }
        while (Repeat());
    }

    // Ends a step of an instruction that waits or repeats, and reports whether it goes on. An interrupt or the trap
    // comes between steps, and returns to the instruction's first prefix, as appendix A.7 of the 80186 Hardware
    // Reference Manual says in comparing the 80186 with the 8086. That manual's section 9.3 and the 80C186XL User's
    // Manual say that it returns to the last prefix, as the 8086 does.
    private bool Repeat()
    {
        _state.Registers.IP = _state.Instruction.Start;
        _spent = 0;
        Commit(Repeating);

        // The choice stands, though HOLD can get the bus in this same clock.
        _state.Source = PendingInterrupt(_state.Held);
        if (!_state.Trapping && _state.Source == I80186InterruptSource.None) { return true; }
        Finish(0);
        return false;
    }

    // Handles one element, and reports whether it is done.
    private bool MoveElement(int operation, bool word)
    {
        ref I8086WordRegisters words = ref _state.Registers.Words;
        bool down = (_state.Registers.Flags & I8086Flags.Direction) != 0;
        ushort step = (ushort)((word ? 2 : 1) * (down ? -1 : 1));
        ushort value = words[AX];
        switch (operation)
        {
            case 0xA4:
                if (!ReadMemory(DataSegment, words[SI], word, out value)
                    || !WriteMemory(ES, words[DI], word, value))
                {
                    return false;
                }

                words[SI] += step;
                words[DI] += step;
                return true;
            case 0x6C:
                if (!Transfer(I8086BusCycle.IoRead, words[DX], I8086Segment.Code, word, ref value)
                    || !WriteMemory(ES, words[DI], word, value))
                {
                    return false;
                }

                words[DI] += step;
                return true;
            case 0x6E:
                if (!ReadMemory(DataSegment, words[SI], word, out value)
                    || !Transfer(I8086BusCycle.IoWrite, words[DX], I8086Segment.Code, word, ref value))
                {
                    return false;
                }

                words[SI] += step;
                return true;
            case 0xA6:
                if (!ReadMemory(DataSegment, words[SI], word, out value)
                    || !ReadMemory(ES, words[DI], word, out ushort other))
                {
                    return false;
                }

                Alu(Compare, value, other, word);
                words[SI] += step;
                words[DI] += step;
                return true;
            case 0xAA:
                if (!WriteMemory(ES, words[DI], word, value)) { return false; }
                words[DI] += step;
                return true;
            case 0xAC:
                if (!ReadMemory(DataSegment, words[SI], word, out value)) { return false; }
                SetRegister(AX, word, value);
                words[SI] += step;
                return true;
            default:
                if (!ReadMemory(ES, words[DI], word, out value)) { return false; }
                Alu(Compare, words[AX], value, word);
                words[DI] += step;
                return true;
        }
    }
}
