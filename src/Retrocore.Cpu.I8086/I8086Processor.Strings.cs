// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // The pairs of string opcodes, by bits 1 to 3.
    private const int Move = 2;
    private const int CompareStrings = 3;
    private const int StoreString = 5;
    private const int LoadString = 6;
    private const int Scan = 7;

    // Runs MOVS, CMPS, STOS, LODS or SCAS, once or as many times as CX and the repeat prefix say.
    private void RunString(byte opcode, bool word)
    {
        const int Test = 0;
        const int First = 1;
        const int Second = 2;
        const int Third = 3;
        const int Continue = 4;
        const int Interrupted = 5;
        const int Restart = 6;

        int operation = (opcode >> 1) & 7;
        switch (_state.Step)
        {
            case Test:
                if (_state.Repeat == 0)
                {
                    Next(operation switch { Scan => 4, CompareStrings => 3, _ => 2 });
                    return;
                }

                if (_state.Registers[CX] == 0)
                {
                    Finish(6);
                    return;
                }

                Next(operation switch { CompareStrings => 10, Scan => 11, _ => 9 });
                return;
            case First:
                if (operation == StoreString)
                {
                    StoreElement(word, _state.Registers[AX]);
                    GoTo(Third, 1);
                    return;
                }

                if (operation == Scan)
                {
                    Read(ES, _state.Registers[DI], word);
                    AdvanceIndex(DI, word);
                    return;
                }

                Read(DataSegment, _state.Registers[SI], word, operation == Move ? 1 : 0);
                AdvanceIndex(SI, word);
                return;
            case Second:
                switch (operation)
                {
                    case Move:
                        StoreElement(word, _state.Operand);
                        return;
                    case CompareStrings:
                        _state.TemporaryB = _state.Operand;
                        Next(2);
                        return;
                    case LoadString:
                        SetRegister(AX, word, _state.Operand);
                        EndElement(Continue, 3);
                        return;
                    default:
                        CompareElement(GetRegister(AX, word), word);
                        EndElement(Continue, 4);
                        return;
                }

            case Third:
                if (operation == CompareStrings)
                {
                    Read(ES, _state.Registers[DI], word);
                    AdvanceIndex(DI, word);
                    _state.Step = 7;
                    return;
                }

                EndElement(Continue, 3);
                return;
            case Continue:
                ContinueString(operation, First, Interrupted);
                return;
            case Interrupted:
                if (TrySuspend()) { Next(4); }
                return;
            case Restart:
                // The interrupt returns to the prefix before the opcode, and so forgets any before that.
                FlushQueue(_state.InstructionPointer - 2);
                Finish(0);
                return;
            default:
                CompareElement(word ? _state.TemporaryB : (byte)_state.TemporaryB, word);
                EndElement(Continue, 4);
                return;
        }
    }

    private void StoreElement(bool word, int value)
    {
        Write(ES, _state.Registers[DI], word, value);
        AdvanceIndex(DI, word);
    }

    private void CompareElement(int left, bool word) =>
        Subtract(left, word ? _state.Operand : (byte)_state.Operand, 0, word);

    private void AdvanceIndex(int register, bool word)
    {
        int size = word ? 2 : 1;
        _state.Registers[register] += (ushort)((_state.Flags & I8086Flags.Direction) != 0 ? -size : size);
    }

    // Ends an unrepeated instruction some clocks after its last access. A repeated comparison also ends here when ZF is
    // not what its prefix repeats for.
    private void EndElement(int next, int clocks)
    {
        if (_state.Repeat == 0)
        {
            Finish(clocks);
            return;
        }

        _state.Registers[CX]--;
        bool compares = (_state.Opcode & 0xF6) == 0xA6;
        if (compares && (_state.Flags & I8086Flags.Zero) != 0 != ((_state.Repeat & 1) != 0))
        {
            Finish(5);
            return;
        }

        GoTo(next, (_state.Opcode & 0xFE) is 0xA4 or 0xAA ? 2 : 4);
    }

    // Looks for an interrupt, which stops the repetition even after the last element, and then at CX.
    private void ContinueString(int operation, int first, int interrupted)
    {
        if (InterruptReady() || _state.PendingTrap)
        {
            GoTo(interrupted, 2);
            return;
        }

        if (_state.Registers[CX] == 0)
        {
            Finish(2);
            return;
        }

        GoTo(first, operation switch { CompareStrings => 4, Scan => 5, _ => 3 });
    }
}
