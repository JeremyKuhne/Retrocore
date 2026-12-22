// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    private const byte AddressErrorVector = 3;
    private const byte DivideByZeroVector = 5;
    private const byte CheckVector = 6;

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
            case M68000Action.LatchSource:
                _source = _data;
                break;
            case M68000Action.Operate:
                Operate((M68000Operation)first, second);
                break;
            case M68000Action.SetCondition:
                _data = Condition(first) ? 0xFFu : 0u;
                break;
            case M68000Action.Exchange:
                (_registers[first], _registers[second]) = (_registers[second], _registers[first]);
                break;
            case M68000Action.LoadQuick:
                _data = (uint)((_ird >> 9) & 7);
                if (_data == 0) { _data = 8; }
                break;
            case M68000Action.AddressToData:
                _data = _address;
                break;
            case M68000Action.Shift:
                Shift(first, second);
                break;
            case M68000Action.BitOperation:
                BitOperation(first, second);
                break;
            case M68000Action.StepAddress:
                _address += (uint)(sbyte)(byte)first;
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
                _tracePending = false;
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
            case M68000Action.Multiply:
                Multiply(signed: first != 0, second);
                break;
            case M68000Action.Divide:
                Divide(signed: first != 0, second);
                break;
            case M68000Action.CheckBounds:
                CheckBounds(first);
                break;
            case M68000Action.BeginTrap:
                // A stopped 68000 has fetched nothing past STOP, so a trace stacks the program counter itself.
                _faultPc = first switch
                {
                    0 => _instructionEnd,
                    1 => _irdAddress,
                    _ => _stopped ? _pc : _pc - 4
                };

                _stopped = false;

                // An instruction that faults on its own opcode is not traced.
                if (first == 1) { _tracePending = false; }
                EnterSupervisor();
                _registers[15] -= 6;
                break;
            case M68000Action.BeginInterrupt:
                _faultPc = _stopped ? _pc : _pc - 4;
                _stopped = false;
                EnterSupervisor();
                _status = (ushort)((_status & ~InterruptMask) | (first << 8));
                _registers[15] -= 6;
                break;
            case M68000Action.AcknowledgedVector:
                _address = (uint)_vector * 4;
                break;
            case M68000Action.ApplyToStatus:
                ApplyToStatus(first, whole: second != 0);
                break;
            case M68000Action.LoadStatus:
                _data = (_data & 0xFFFF_0000) | _status;
                break;
            case M68000Action.Refetch:
                _pc = _instructionEnd;
                break;
            case M68000Action.ResetDevices:
                DevicesReset?.Invoke();
                break;
            case M68000Action.Stop:
                _stopped = true;
                break;
            case M68000Action.ToUserStack:
                _otherStackPointer = _registers[first];
                break;
            case M68000Action.FromUserStack:
                _registers[first] = _otherStackPointer;
                break;
            case M68000Action.TestAndSet:
                SetNegativeZero(_data, Byte);
                _status &= unchecked((ushort)~(Overflow | Carry));
                _data |= 0x80;
                break;
            case M68000Action.RegisterByte:
                _data = (_registers[first] >> second) & 0xFF;
                break;
            case M68000Action.StoreByte:
                _registers[first] = (_registers[first] & ~(0xFFu << second)) | ((_data & 0xFF) << second);
                break;
            default:
                throw new UnreachableException($"Unhandled 68000 action {micro.Action}.");
        }
    }

    // Applies an operation to the data latch with the source latch, setting the flags it sets.
    private void Operate(M68000Operation operation, int size)
    {
        uint mask = size == Byte ? 0xFFu : size == Word ? 0xFFFFu : uint.MaxValue;
        uint sign = size == Byte ? 0x80u : size == Word ? 0x8000u : 0x8000_0000u;
        uint destination = _data & mask;
        uint source = _source & mask;
        uint extend = (_status & Extend) != 0 ? 1u : 0u;
        uint result;
        switch (operation)
        {
            case M68000Operation.Add:
            case M68000Operation.AddExtended:
            {
                ulong sum = (ulong)destination + source + (operation == M68000Operation.AddExtended ? extend : 0);
                result = (uint)sum & mask;
                bool carry = (sum >> (size == Byte ? 8 : size == Word ? 16 : 32)) != 0;
                bool overflow = ((~(destination ^ source) & (destination ^ result)) & sign) != 0;
                SetArithmetic(result, sign, carry, overflow, extended: operation == M68000Operation.AddExtended, setExtend: true);
                break;
            }

            case M68000Operation.Subtract:
            case M68000Operation.SubtractExtended:
            case M68000Operation.Compare:
            case M68000Operation.Negate:
            case M68000Operation.NegateExtended:
            {
                if (operation is M68000Operation.Negate or M68000Operation.NegateExtended)
                {
                    source = destination;
                    destination = 0;
                }

                uint borrow = operation is M68000Operation.SubtractExtended or M68000Operation.NegateExtended ? extend : 0;
                ulong difference = (ulong)destination - source - borrow;
                result = (uint)difference & mask;
                bool carry = ((ulong)source + borrow) > destination;
                bool overflow = (((destination ^ source) & (destination ^ result)) & sign) != 0;
                SetArithmetic(
                    result,
                    sign,
                    carry,
                    overflow,
                    extended: operation is M68000Operation.SubtractExtended or M68000Operation.NegateExtended,
                    setExtend: operation != M68000Operation.Compare);

                if (operation == M68000Operation.Compare)
                {
                    return;
                }

                break;
            }

            case M68000Operation.And:
                result = destination & source;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.Or:
                result = destination | source;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.ExclusiveOr:
                result = destination ^ source;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.Not:
                result = ~destination & mask;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.Clear:
                result = 0;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.Test:
                SetLogical(destination, sign, mask);
                return;
            case M68000Operation.Extend:
                result = size == Word ? (uint)(sbyte)destination & 0xFFFF : (uint)(short)destination;
                SetLogical(result, sign, mask);
                break;
            case M68000Operation.Swap:
                result = (_data << 16) | (_data >> 16);
                SetLogical(result, 0x8000_0000u, uint.MaxValue);
                _data = result;
                return;
            case M68000Operation.AddAddress:
                _data += size == Word ? (uint)(short)_source : _source;
                return;
            case M68000Operation.SubtractAddress:
                _data -= size == Word ? (uint)(short)_source : _source;
                return;
            case M68000Operation.AddDecimal:
            case M68000Operation.SubtractDecimal:
            case M68000Operation.NegateDecimal:
                result = Decimal(operation, destination, source, extend);
                break;
            case M68000Operation.CompareAddress:
            {
                // A long comparison with the source sign-extended from a word.
                uint full = size == Word ? (uint)(short)_source : _source;
                ulong difference = (ulong)_data - full;
                uint value = (uint)difference;
                bool overflow = (((_data ^ full) & (_data ^ value)) & 0x8000_0000u) != 0;
                SetArithmetic(value, 0x8000_0000u, full > _data, overflow, extended: false, setExtend: false);
                return;
            }

            default:
                throw new UnreachableException($"Unhandled 68000 operation {operation}.");
        }

        _data = (_data & ~mask) | result;
    }

    // Shifts or rotates the data latch in closed form, matching the 68000's bit-by-bit semantics.
    private void Shift(int kind, int size)
    {
        int bits = size == Byte ? 8 : size == Word ? 16 : 32;
        ulong mask = (1UL << bits) - 1;
        ulong sign = 1UL << (bits - 1);
        ulong value = _data & mask;
        int count = (kind & 8) != 0 ? 1 : (int)(_source & 63);
        bool left = (kind & 1) != 0;
        int type = (kind >> 1) & 3;
        int flags = _status & ~(Negative | Zero | Overflow | Carry);
        bool extend = (_status & Extend) != 0;
        bool carry;
        bool overflow = false;

        if (count == 0)
        {
            // With no count, C is X for a rotate through X and clear otherwise.
            carry = type == 2 && extend;
        }
        else
        {
            switch (type)
            {
                case 0 when left:
                {
                    if (count >= bits)
                    {
                        overflow = value != 0;
                        carry = count == bits && (value & 1) != 0;
                        value = 0;
                    }
                    else
                    {
                        ulong topMask = mask & ~(mask >> (count + 1));
                        ulong top = value & topMask;
                        overflow = top != 0 && top != topMask;
                        carry = ((value >> (bits - count)) & 1) != 0;
                        value = (value << count) & mask;
                    }

                    extend = carry;
                    break;
                }

                case 0:
                {
                    bool negative = (value & sign) != 0;
                    if (count >= bits)
                    {
                        carry = negative;
                        value = negative ? mask : 0;
                    }
                    else
                    {
                        carry = ((value >> (count - 1)) & 1) != 0;
                        value = (value >> count) | (negative ? (mask & ~(mask >> count)) : 0);
                    }

                    extend = carry;
                    break;
                }

                case 1 when left:
                {
                    carry = count <= bits && ((value >> (bits - count)) & 1) != 0;
                    value = (value << count) & mask;
                    extend = carry;
                    break;
                }

                case 1:
                {
                    carry = count <= bits && ((value >> (count - 1)) & 1) != 0;
                    value >>= count;
                    extend = carry;
                    break;
                }

                case 2:
                {
                    int width = bits + 1;
                    ulong xBit = 1UL << bits;
                    ulong ringMask = (1UL << width) - 1;
                    ulong ring = value | (extend ? xBit : 0);
                    int mod = width == 33
                        ? (count < 33 ? count : count - 33)
                        : count % width;

                    if (mod != 0)
                    {
                        ring = left
                            ? ((ring << mod) | (ring >> (width - mod))) & ringMask
                            : ((ring >> mod) | (ring << (width - mod))) & ringMask;
                    }

                    value = ring & mask;
                    extend = (ring & xBit) != 0;
                    carry = extend;
                    break;
                }

                default:
                {
                    int mod = count & (bits - 1);
                    if (mod != 0)
                    {
                        value = left
                            ? ((value << mod) | (value >> (bits - mod))) & mask
                            : ((value >> mod) | (value << (bits - mod))) & mask;
                    }

                    carry = left ? (value & 1) != 0 : (value & sign) != 0;
                    break;
                }
            }
        }

        if ((value & sign) != 0) { flags |= Negative; }
        if (value == 0) { flags |= Zero; }
        if (overflow) { flags |= Overflow; }
        if (carry) { flags |= Carry; }
        if (type != 3 && count != 0) { flags = extend ? flags | Extend : flags & ~Extend; }

        _status = (ushort)flags;
        _data = (_data & ~(uint)mask) | (uint)value;
    }

    // Tests a bit into Z, then changes, clears or sets it.
    private void BitOperation(int operation, int size)
    {
        int bit = (int)(_source & (size == Byte ? 7u : 31u));
        uint mask = 1u << bit;
        _status = (_data & mask) == 0 ? (ushort)(_status | Zero) : (ushort)(_status & ~Zero);
        _data = operation switch
        {
            1 => _data ^ mask,
            2 => _data & ~mask,
            3 => _data | mask,
            _ => _data
        };
    }

    // Sets N, Z, V and C, and X with C where the operation sets it; an extended one only clears Z.
    private void SetArithmetic(uint result, uint sign, bool carry, bool overflow, bool extended, bool setExtend)
    {
        int flags = _status & ~(Negative | Overflow | Carry | (extended ? 0 : Zero) | (setExtend ? Extend : 0));
        if ((result & sign) != 0) { flags |= Negative; }
        if (result != 0) { if (extended) { flags &= ~Zero; } }
        else if (!extended) { flags |= Zero; }

        if (overflow) { flags |= Overflow; }
        if (carry)
        {
            flags |= Carry;
            if (setExtend) { flags |= Extend; }
        }

        _status = (ushort)flags;
    }

    // Sets N and Z and clears V and C, as the logical operations do.
    private void SetLogical(uint result, uint sign, uint mask)
    {
        int flags = _status & ~(Negative | Zero | Overflow | Carry);
        if ((result & sign) != 0) { flags |= Negative; }
        if ((result & mask) == 0) { flags |= Zero; }
        _status = (ushort)flags;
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

    // ANDI, ORI, EORI or MOVE (operation 0 to 3) of the source latch into the condition codes or the whole status
    // register; a change of S swaps the stack pointers.
    private void ApplyToStatus(int operation, bool whole)
    {
        int value = (int)(_source & 0xFFFF);
        int result = operation switch
        {
            0 => _status & value,
            1 => _status | value,
            2 => _status ^ value,
            _ => value
        };

        if (!whole)
        {
            _status = (ushort)((_status & 0xFF00) | (result & ConditionCodes));
            return;
        }

        bool wasSupervisor = (_status & Supervisor) != 0;
        _status = (ushort)(result & Implemented);
        if (wasSupervisor != ((_status & Supervisor) != 0))
        {
            (_registers[15], _otherStackPointer) = (_otherStackPointer, _registers[15]);
        }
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

    // An odd word access: the cycle runs without address strobe, then the 68000 takes a group 0 exception, vector 3.
    private void AddressError(uint address, bool read, bool program)
    {
        _clocks += 4;
        GroupZero(AddressErrorVector, address, read, program);
    }

    // A group 0 exception, an address or bus error, after the faulting cycle: the 68000 stacks a 7-word frame and
    // takes the vector. Another before the handler's first instruction (or an interrupt) starts halts it, as a double
    // bus fault does.
    private void GroupZero(int vector, uint address, bool read, bool program)
    {
        _count = 0;
        _index = 0;
        if (_exceptionInProgress)
        {
            _halted = true;
            return;
        }

        _exceptionInProgress = true;
        _sequence = M68000Sequence.Fault;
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
        TakeVector(vector);
    }

    // A group 1 or 2 exception's frame and vector: the program counter (after the instruction, or the opcode's own
    // address) goes on the supervisor stack, low word first, then the status register and the program counter's high
    // word. TRAPV refills the prefetch's second word, in supervisor mode, before its frame.
    private void Trap(int vector, bool atOpcode = false, bool prefetchFirst = false)
    {
        Act(M68000Action.BeginTrap, atOpcode ? 1 : 0);
        if (prefetchFirst) { Emit(M68000MicroKind.Prefetch); }
        FrameWord(4, 0);
        FrameWord(0, 2);
        FrameWord(2, 1);
        TakeVector(vector);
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
