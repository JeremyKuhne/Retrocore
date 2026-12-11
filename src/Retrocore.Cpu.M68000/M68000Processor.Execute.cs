// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    private const byte AddressErrorVector = 3;

    // The status register an exception stacks.
    private ushort _savedStatus;

    private void Act(in M68000Micro micro)
    {
        int first = micro.First;
        int second = micro.Second;
        switch (micro.Action)
        {
            case M68000Action.TakeExtension:
                _extension = _irc;
                _extensionAddress = _pc - 2;
                _instructionEnd += 2;
                break;
            case M68000Action.TakeExtensionHigh:
                _extension = (uint)_irc << 16;
                _extensionAddress = _pc - 2;
                _instructionEnd += 2;
                break;
            case M68000Action.TakeExtensionLow:
                _extension |= _irc;
                _instructionEnd += 2;
                break;
            case M68000Action.LoadRegister:
                _data = _registers[first];
                break;
            case M68000Action.LoadImmediate:
                _data = second == Byte ? _extension & 0xFF : second == Word ? _extension & 0xFFFF : _extension;
                break;
            case M68000Action.AddressRegister:
                _address = _registers[first];
                break;
            case M68000Action.PostIncrement:
                // A byte or word step shows even if the cycle faults; a long one waits for both words.
                _address = _registers[first];
                if (second != Long) { _registers[first] += StepSize(first, second); }
                break;
            case M68000Action.PreDecrement:
                _registers[first] -= StepSize(first, second);
                _address = _registers[first];
                break;
            case M68000Action.PreDecrementLater:
                _address = _registers[first] - StepSize(first, second);
                break;
            case M68000Action.DisplacedRegister:
                _address = _registers[first] + (uint)(short)_extension;
                break;
            case M68000Action.IndexedRegister:
                _address = _registers[first] + Index();
                break;
            case M68000Action.AbsoluteShort:
                _address = (uint)(short)_extension;
                break;
            case M68000Action.AbsoluteLong:
                _address = _extension;
                break;
            case M68000Action.DisplacedProgram:
                _address = _extensionAddress + (uint)(short)_extension;
                break;
            case M68000Action.IndexedProgram:
                _address = _extensionAddress + Index();
                break;
            case M68000Action.MoveFlags:
                SetNegativeZero(_data, second);
                _status &= unchecked((ushort)~(Overflow | Carry));
                break;
            case M68000Action.StoreData:
                _registers[first] = Merge(_registers[first], _data, second);
                break;
            case M68000Action.StoreAddress:
                _registers[first] = second == Word ? (uint)(short)_data : _data;
                break;
            case M68000Action.LoadEffectiveAddress:
                _registers[first] = _address;
                break;
            case M68000Action.Jump:
                _pc = _address;
                break;
            case M68000Action.BranchShort:
                _address = _irdAddress + 2 + (uint)(sbyte)_ird;
                break;
            case M68000Action.BranchWord:
                _address = _extensionAddress + (uint)(short)_extension;
                break;
            case M68000Action.ReturnAddress:
                _data = _instructionEnd;
                break;
            case M68000Action.Push:
                _registers[15] -= 4;
                _address = _registers[15];
                break;
            case M68000Action.Pop:
                _address = _registers[15];
                _registers[15] += 4;
                break;
            case M68000Action.DataToAddress:
                _address = _data;
                break;
            case M68000Action.BeginGroupZero:
                EnterSupervisor();
                _registers[15] -= 14;
                break;
            case M68000Action.FrameWord:
                _address = _registers[15] + (uint)first;
                _data = second switch
                {
                    0 => _faultPc & 0xFFFF,
                    1 => _faultPc >> 16,
                    2 => _savedStatus,
                    3 => _ir,
                    4 => _faultAddress & 0xFFFF,
                    5 => _faultAddress >> 16,
                    _ => _faultStatus
                };

                break;
            case M68000Action.SignedOpcodeByte:
                _data = (uint)(sbyte)_ird;
                break;
            case M68000Action.DecrementCounter:
                _registers[first] = (_registers[first] & 0xFFFF_0000) | (ushort)(_registers[first] - 1);
                break;
            case M68000Action.FaultProgramCounter:
                _faultPc = _irdAddress + 4 + (uint)(sbyte)first;
                break;
            case M68000Action.FaultAtAddress:
                _faultPc = _address;
                break;
            case M68000Action.Increment:
                _registers[first] += StepSize(first, second);
                break;
            case M68000Action.LowWordFlags:
                SetNegativeZero(_data, Word);
                _status &= unchecked((ushort)~(Overflow | Carry));
                break;
            case M68000Action.NegativeZero:
                SetNegativeZero(_data, Long);
                break;
            case M68000Action.CounterExpired:
                _address = _pc;
                break;
            case M68000Action.Vector:
                _address = (uint)first * 4;
                break;
            default:
                throw new UnreachableException($"Unhandled 68000 action {micro.Action}.");
        }
    }

    // Replaces a register's low byte, low word or all of it.
    private static uint Merge(uint register, uint value, int size) => size switch
    {
        Byte => (register & 0xFFFF_FF00) | (value & 0xFF),
        Word => (register & 0xFFFF_0000) | (value & 0xFFFF),
        _ => value
    };

    // (An)+ and -(An) step by the operand's size, except that the stack pointer stays word-aligned for bytes.
    private static uint StepSize(int register, int size) => size switch
    {
        Byte => register == 15 ? 2u : 1u,
        Word => 2u,
        _ => 4u
    };

    // A brief extension word's index register, word or long, plus its 8-bit displacement.
    private uint Index()
    {
        uint register = _registers[(int)((_extension >> 12) & 15)];
        uint index = (_extension & 0x800) != 0 ? register : (uint)(short)register;
        return index + (uint)(sbyte)_extension;
    }

    private void SetNegativeZero(uint value, int size)
    {
        uint sign = size == Byte ? 0x80u : size == Word ? 0x8000u : 0x8000_0000u;
        uint mask = size == Byte ? 0xFFu : size == Word ? 0xFFFFu : uint.MaxValue;
        ushort flags = (ushort)(_status & unchecked((ushort)~(Negative | Zero)));
        if ((value & sign) != 0) { flags |= Negative; }
        if ((value & mask) == 0) { flags |= Zero; }
        _status = flags;
    }

    // Saves the status register, then sets S, clears T and switches to the supervisor stack.
    private void EnterSupervisor()
    {
        _savedStatus = _status;
        if ((_status & Supervisor) == 0)
        {
            (_registers[15], _otherStackPointer) = (_otherStackPointer, _registers[15]);
        }

        _status = (ushort)((_status | Supervisor) & ~M68000StatusBits.Trace);
    }

    // An odd word access: the cycle runs without address strobe, then the 68000 stacks a group 0 frame and takes
    // vector 3. Another before the handler's first instruction starts halts it.
    private void AddressError(uint address, bool read, bool program)
    {
        _clocks += 4;
        _count = 0;
        _index = 0;
        if (_exceptionInProgress)
        {
            _halted = true;
            return;
        }

        _exceptionInProgress = true;
        _faultAddress = address;
        // The status word's high bits are IR's, as MAME's microcoded 68000 leaves them; and SingleStepTests, made
        // from it, clear I/N for every access, which this follows.
        _faultStatus = (ushort)((_ir & 0xFFE0) | (read ? 0x10 : 0) | (int)FunctionCode(program));
        Idle(8);
        Act(M68000Action.BeginGroupZero);
        FrameWord(12, 0);
        FrameWord(8, 2);
        FrameWord(10, 1);
        FrameWord(6, 3);
        FrameWord(4, 4);
        FrameWord(0, 6);
        FrameWord(2, 5);
        TakeVector(AddressErrorVector);
    }

    private void FrameWord(int offset, int value)
    {
        Act(M68000Action.FrameWord, offset, value);
        Emit(M68000MicroKind.Write);
    }

    // Reads a vector, then refills the prefetch from it.
    private void TakeVector(int vector)
    {
        Act(M68000Action.Vector, vector);
        Emit(M68000MicroKind.Read, access: M68000Access.High);
        Emit(M68000MicroKind.Read, access: M68000Access.Next);
        Act(M68000Action.DataToAddress);
        Act(M68000Action.Jump);
        Emit(M68000MicroKind.Prefetch);
        Idle(2);
        Emit(M68000MicroKind.PrefetchLast);
    }
}
