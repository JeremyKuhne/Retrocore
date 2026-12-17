// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private static readonly (MemoryOperation Operation, MemoryAddressing Addressing)[] s_memoryEncodings = MemoryEncodings();

    private static (MemoryOperation Operation, MemoryAddressing Addressing)[] MemoryEncodings()
    {
        InstructionSet set = W65C816Isa.Set;
        var table = new (MemoryOperation Operation, MemoryAddressing Addressing)[256];
        foreach (IsaEncoding encoding in set.Encodings)
        {
            string mnemonic = set.MnemonicName(encoding.Mnemonic);
            if (!Enum.TryParse(mnemonic, ignoreCase: true, out MemoryOperation operation)) { continue; }

            string name = set.GetForm(encoding.Form).Name;
            if (!Enum.TryParse(name, out MemoryAddressing addressing))
            {
                throw new InvalidOperationException($"Unexpected W65C816 memory form: {mnemonic} {name}.");
            }

            table[encoding.Opcode] = (operation, addressing);
        }

        return table;
    }

    // WDC Table 5-7 rows 1a, 4a-7, 10a-17, 23 and 24. Pointer fetch and final operand use separate banks.
    private bool TryStartMemoryOperation(byte opcode)
    {
        (_state.MemoryOperation, _state.MemoryAddressing) = s_memoryEncodings[opcode];
        if (_state.MemoryOperation == MemoryOperation.None) { return false; }

        _state.MemoryWide = _state.MemoryOperation is MemoryOperation.Ldx
            or MemoryOperation.Ldy
            or MemoryOperation.Stx
            or MemoryOperation.Sty
            or MemoryOperation.Cpx
            or MemoryOperation.Cpy ? !IndexIsByte : !AccumulatorIsByte;

        _state.MemoryWrite = _state.MemoryOperation is MemoryOperation.Sta or MemoryOperation.Stx or MemoryOperation.Sty or MemoryOperation.Stz;
        _state.MemoryModify = _state.MemoryOperation is MemoryOperation.Asl
            or MemoryOperation.Lsr
            or MemoryOperation.Rol
            or MemoryOperation.Ror
            or MemoryOperation.Inc
            or MemoryOperation.Dec
            or MemoryOperation.Tsb
            or MemoryOperation.Trb;

        _state.MemoryMask = AddressMask;
        switch (_state.MemoryAddressing)
        {
            case MemoryAddressing.Accumulator:
                AddSteps(MicroStep.ModifyAccumulator);
                break;
            case MemoryAddressing.ImmediateM:
            case MemoryAddressing.ImmediateX:
                AddSteps(MicroStep.LoadImmediateLow);
                if (_state.MemoryWide) { AddSteps(MicroStep.LoadImmediateHigh); }
                break;
            case MemoryAddressing.Absolute:
            case MemoryAddressing.AbsoluteIndexedX:
            case MemoryAddressing.AbsoluteIndexedY:
                AddSteps(MicroStep.OperandLow, MicroStep.MemoryAddressHigh);
                break;
            case MemoryAddressing.AbsoluteLong:
            case MemoryAddressing.AbsoluteLongIndexedX:
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.MemoryAddressBank);
                break;
            default:
                AddSteps(MicroStep.MemoryOffset);
                break;
        }

        return true;
    }

    private void ResolveMemoryOffset()
    {
        AdvanceProgram();
        bool stack = _state.MemoryAddressing is MemoryAddressing.StackRelative or MemoryAddressing.StackRelativeIndirectIndexedY;
        bool isolatedPage = !stack && _state.Emulation && (_state.D & byte.MaxValue) == 0;
        ushort index = _state.MemoryAddressing switch
        {
            MemoryAddressing.DirectPageIndexedX or MemoryAddressing.DirectPageIndexedIndirect => _state.X,
            MemoryAddressing.DirectPageIndexedY => _state.Y,
            _ => 0
        };

        if (stack || (_state.D & byte.MaxValue) != 0) { AddSteps(MicroStep.IdlePreviousProgram); }
        if (_state.MemoryAddressing is MemoryAddressing.DirectPageIndexedX
            or MemoryAddressing.DirectPageIndexedY
            or MemoryAddressing.DirectPageIndexedIndirect)
        {
            AddSteps(MicroStep.IdlePreviousProgram);
        }

        ushort offset = stack
            ? unchecked((ushort)(_state.S + _state.BusValue))
            : isolatedPage
                ? (ushort)((_state.D & 0xFF00) | ((_state.BusValue + index) & byte.MaxValue))
                : unchecked((ushort)(_state.D + _state.BusValue + index));

        switch (_state.MemoryAddressing)
        {
            case MemoryAddressing.DirectPage:
            case MemoryAddressing.DirectPageIndexedX:
            case MemoryAddressing.DirectPageIndexedY:
            case MemoryAddressing.StackRelative:
                _state.MemoryMask = ushort.MaxValue;
                _state.MemoryAddress = offset;
                ScheduleMemoryTransfer();
                break;
            default:
                bool longPointer = _state.MemoryAddressing is MemoryAddressing.DirectPageIndirectLong
                    or MemoryAddressing.DirectPageIndirectLongIndexedY;

                _state.PointerAddress = offset;
                _state.PointerMask = isolatedPage && !longPointer ? (ushort)byte.MaxValue : ushort.MaxValue;
                AddSteps(MicroStep.MemoryPointerLow, MicroStep.MemoryPointerHigh);
                if (longPointer) { AddSteps(MicroStep.MemoryPointerBank); }
                break;
        }
    }

    private ushort PointerByteAddress(int offset) =>
        (ushort)((_state.PointerAddress & ~_state.PointerMask) | ((_state.PointerAddress + offset) & _state.PointerMask));

    private void ResolveMemoryPointer(bool longPointer)
    {
        uint bank = (uint)(longPointer ? _state.BusValue : _state.Dbr) << 16;
        uint address = bank | _state.Operand;
        if (_state.MemoryAddressing == MemoryAddressing.StackRelativeIndirectIndexedY)
        {
            _state.IndexedIdleAddress = PointerByteAddress(1);
            AddSteps(MicroStep.IndexedMemoryIdle);
            ScheduleIndexedMemoryTransfer(address, _state.Y, conditionalPenalty: false);
        }
        else
        {
            bool indexed = _state.MemoryAddressing is MemoryAddressing.DirectPageIndirectIndexedY
                or MemoryAddressing.DirectPageIndirectLongIndexedY;

            ScheduleIndexedMemoryTransfer(address, indexed ? _state.Y : (ushort)0, conditionalPenalty: indexed && !longPointer);
        }
    }

    private void ScheduleIndexedMemoryTransfer(uint basis, ushort index, bool conditionalPenalty)
    {
        _state.MemoryAddress = (basis + index) & AddressMask;
        if (conditionalPenalty
            && (_state.MemoryWrite || _state.MemoryModify || !IndexIsByte || (basis & 0xFFFF00) != (_state.MemoryAddress & 0xFFFF00)))
        {
            _state.IndexedIdleAddress = (basis & 0xFFFF00) | (_state.MemoryAddress & byte.MaxValue);
            AddSteps(MicroStep.IndexedMemoryIdle);
        }

        ScheduleMemoryTransfer();
    }

    private void ScheduleMemoryTransfer()
    {
        if (_state.MemoryModify)
        {
            AddSteps(MicroStep.ReadLockedLow);
            if (_state.MemoryWide) { AddSteps(MicroStep.ReadLockedHigh); }
            AddSteps(MicroStep.ModifyLocked);
            if (_state.MemoryWide) { AddSteps(MicroStep.WriteLockedHigh); }
            AddSteps(MicroStep.WriteLockedLow);
        }
        else if (_state.MemoryWrite)
        {
            AddSteps(MicroStep.WriteMemoryLow);
            if (_state.MemoryWide) { AddSteps(MicroStep.WriteMemoryHigh); }
        }
        else
        {
            AddSteps(MicroStep.ReadMemoryLow);
            if (_state.MemoryWide) { AddSteps(MicroStep.ReadMemoryHigh); }
        }
    }

    private ushort MemoryStoreValue => _state.MemoryOperation switch
    {
        MemoryOperation.Sta => _state.A,
        MemoryOperation.Stx => _state.X,
        MemoryOperation.Sty => _state.Y,
        MemoryOperation.Stz => 0,
        _ => throw new InvalidOperationException("The opcode is not a store.")
    };

    private uint NextMemoryAddress => (_state.MemoryAddress + 1) & _state.MemoryMask;
}
