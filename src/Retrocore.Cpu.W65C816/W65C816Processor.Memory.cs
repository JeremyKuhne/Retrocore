// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private static readonly (MemoryOperation Operation, MemoryAddressing Addressing)[] s_memoryEncodings = MemoryEncodings();

    private MemoryOperation _memoryOperation;
    private MemoryAddressing _memoryAddressing;
    private bool _memoryWide;
    private bool _memoryWrite;
    private bool _memoryModify;
    private uint _memoryAddress;
    private uint _memoryMask;
    private uint _indexedIdleAddress;
    private ushort _pointerAddress;
    private ushort _pointerMask;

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
        (_memoryOperation, _memoryAddressing) = s_memoryEncodings[opcode];
        if (_memoryOperation == MemoryOperation.None) { return false; }

        _memoryWide = _memoryOperation is MemoryOperation.Ldx
            or MemoryOperation.Ldy
            or MemoryOperation.Stx
            or MemoryOperation.Sty
            or MemoryOperation.Cpx
            or MemoryOperation.Cpy ? !IndexIsByte : !AccumulatorIsByte;

        _memoryWrite = _memoryOperation is MemoryOperation.Sta or MemoryOperation.Stx or MemoryOperation.Sty or MemoryOperation.Stz;
        _memoryModify = _memoryOperation is MemoryOperation.Asl
            or MemoryOperation.Lsr
            or MemoryOperation.Rol
            or MemoryOperation.Ror
            or MemoryOperation.Inc
            or MemoryOperation.Dec
            or MemoryOperation.Tsb
            or MemoryOperation.Trb;

        _memoryMask = AddressMask;
        switch (_memoryAddressing)
        {
            case MemoryAddressing.Accumulator:
                AddSteps(MicroStep.ModifyAccumulator);
                break;
            case MemoryAddressing.ImmediateM:
            case MemoryAddressing.ImmediateX:
                AddSteps(MicroStep.LoadImmediateLow);
                if (_memoryWide) { AddSteps(MicroStep.LoadImmediateHigh); }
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
        bool stack = _memoryAddressing is MemoryAddressing.StackRelative or MemoryAddressing.StackRelativeIndirectIndexedY;
        bool isolatedPage = !stack && _emulation && (_d & byte.MaxValue) == 0;
        ushort index = _memoryAddressing switch
        {
            MemoryAddressing.DirectPageIndexedX or MemoryAddressing.DirectPageIndexedIndirect => _x,
            MemoryAddressing.DirectPageIndexedY => _y,
            _ => 0
        };

        if (stack || (_d & byte.MaxValue) != 0) { AddSteps(MicroStep.IdlePreviousProgram); }
        if (_memoryAddressing is MemoryAddressing.DirectPageIndexedX
            or MemoryAddressing.DirectPageIndexedY
            or MemoryAddressing.DirectPageIndexedIndirect)
        {
            AddSteps(MicroStep.IdlePreviousProgram);
        }

        ushort offset = stack
            ? unchecked((ushort)(_s + _busValue))
            : isolatedPage
                ? (ushort)((_d & 0xFF00) | ((_busValue + index) & byte.MaxValue))
                : unchecked((ushort)(_d + _busValue + index));

        switch (_memoryAddressing)
        {
            case MemoryAddressing.DirectPage:
            case MemoryAddressing.DirectPageIndexedX:
            case MemoryAddressing.DirectPageIndexedY:
            case MemoryAddressing.StackRelative:
                _memoryMask = ushort.MaxValue;
                _memoryAddress = offset;
                ScheduleMemoryTransfer();
                break;
            default:
                bool longPointer = _memoryAddressing is MemoryAddressing.DirectPageIndirectLong
                    or MemoryAddressing.DirectPageIndirectLongIndexedY;

                _pointerAddress = offset;
                _pointerMask = isolatedPage && !longPointer ? (ushort)byte.MaxValue : ushort.MaxValue;
                AddSteps(MicroStep.MemoryPointerLow, MicroStep.MemoryPointerHigh);
                if (longPointer) { AddSteps(MicroStep.MemoryPointerBank); }
                break;
        }
    }

    private ushort PointerByteAddress(int offset) =>
        (ushort)((_pointerAddress & ~_pointerMask) | ((_pointerAddress + offset) & _pointerMask));

    private void ResolveMemoryPointer(bool longPointer)
    {
        uint bank = (uint)(longPointer ? _busValue : _dbr) << 16;
        uint address = bank | _operand;
        if (_memoryAddressing == MemoryAddressing.StackRelativeIndirectIndexedY)
        {
            _indexedIdleAddress = PointerByteAddress(1);
            AddSteps(MicroStep.IndexedMemoryIdle);
            ScheduleIndexedMemoryTransfer(address, _y, conditionalPenalty: false);
        }
        else
        {
            bool indexed = _memoryAddressing is MemoryAddressing.DirectPageIndirectIndexedY
                or MemoryAddressing.DirectPageIndirectLongIndexedY;

            ScheduleIndexedMemoryTransfer(address, indexed ? _y : (ushort)0, conditionalPenalty: indexed && !longPointer);
        }
    }

    private void ScheduleIndexedMemoryTransfer(uint basis, ushort index, bool conditionalPenalty)
    {
        _memoryAddress = (basis + index) & AddressMask;
        if (conditionalPenalty
            && (_memoryWrite || _memoryModify || !IndexIsByte || (basis & 0xFFFF00) != (_memoryAddress & 0xFFFF00)))
        {
            _indexedIdleAddress = (basis & 0xFFFF00) | (_memoryAddress & byte.MaxValue);
            AddSteps(MicroStep.IndexedMemoryIdle);
        }

        ScheduleMemoryTransfer();
    }

    private void ScheduleMemoryTransfer()
    {
        if (_memoryModify)
        {
            AddSteps(MicroStep.ReadLockedLow);
            if (_memoryWide) { AddSteps(MicroStep.ReadLockedHigh); }
            AddSteps(MicroStep.ModifyLocked);
            if (_memoryWide) { AddSteps(MicroStep.WriteLockedHigh); }
            AddSteps(MicroStep.WriteLockedLow);
        }
        else if (_memoryWrite)
        {
            AddSteps(MicroStep.WriteMemoryLow);
            if (_memoryWide) { AddSteps(MicroStep.WriteMemoryHigh); }
        }
        else
        {
            AddSteps(MicroStep.ReadMemoryLow);
            if (_memoryWide) { AddSteps(MicroStep.ReadMemoryHigh); }
        }
    }

    private ushort MemoryStoreValue => _memoryOperation switch
    {
        MemoryOperation.Sta => _a,
        MemoryOperation.Stx => _x,
        MemoryOperation.Sty => _y,
        MemoryOperation.Stz => 0,
        _ => throw new InvalidOperationException("The opcode is not a store.")
    };

    private uint NextMemoryAddress => (_memoryAddress + 1) & _memoryMask;
}
