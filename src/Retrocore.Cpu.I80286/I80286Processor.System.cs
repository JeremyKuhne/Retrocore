// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// The instructions after 0F, which set up protected mode and check selectors, and ARPL.
public sealed partial class I80286Processor<TBus>
{
    // SMSW gives the bits that mean nothing as ones.
    private const ushort FixedStatus = 0xFFF0;

    private void ExecuteExtended()
    {
        switch (_state.Instruction.Opcode)
        {
            case 0 when IsProtected:
                ExecuteSelectorGroup();
                return;
            case 1:
                ExecuteTableGroup();
                return;
            case 2 when IsProtected:
            case 3 when IsProtected:
                LoadDescriptorPart(isLimit: _state.Instruction.Opcode == 3);
                return;
            case 6:
                if (!CheckMostPrivileged()) { return; }
                _state.Registers.Status &= ~I80286MachineStatus.TaskSwitched;
                Finish(2);
                return;
            default:
                InvalidOpcode();
                return;
        }
    }

    private bool CheckMostPrivileged() => !IsProtected || _state.Registers.Level == 0 || Fault(GeneralProtection, 0);

    // SLDT, STR, LLDT, LTR, VERR and VERW.
    private void ExecuteSelectorGroup()
    {
        int operation = RegisterField;
        if (operation <= 1)
        {
            I80286SegmentRegister stored = operation == 0 ? _state.Registers.LocalTable : _state.Registers.Task;
            if (WriteOperand(word: true, stored.Selector)) { Finish(OperandIsRegister ? 2 : 3); }
            return;
        }

        if (operation > 5)
        {
            InvalidOpcode();
            return;
        }

        if ((operation <= 3 && !CheckMostPrivileged()) || !ReadOperand(word: true, out ushort selector)) { return; }
        switch (operation)
        {
            case 2:
                LoadLocalTable(selector);
                return;
            case 3:
                LoadTaskRegister(selector);
                return;
            default:
                if (!ReadVisible(selector, out I80286Descriptor descriptor, out bool visible)) { return; }
                SetZero(visible && (operation == 4 ? descriptor.IsReadable : descriptor.IsWritable));
                Finish(OperandIsRegister ? 6 : 4);
                return;
        }
    }

    private void LoadLocalTable(ushort selector)
    {
        I80286SegmentRegister table = new(selector, 0, 0, 0);
        if (!IsNull(selector) && !ReadLocalTable(selector, GeneralProtection, NotPresent, out table)) { return; }
        _state.Registers.LocalTable = table;
        Finish(OperandIsRegister ? 9 : 7);
    }

    private void LoadTaskRegister(ushort selector)
    {
        if (IsNull(selector))
        {
            FaultSelector(GeneralProtection, 0);
            return;
        }

        if (!ReadTask(selector, out I80286Descriptor task) || !WriteAccess(task.Address, task.Access | 2)) { return; }
        _state.Registers.Task = new(selector, task.Base, task.Limit, (byte)(task.Access | 2));
        Finish(OperandIsRegister ? 9 : 7);
    }

    // SGDT, SIDT, LGDT, LIDT, SMSW and LMSW.
    private void ExecuteTableGroup()
    {
        int operation = RegisterField;
        switch (operation)
        {
            case <= 3 when !OperandIsRegister:
                MoveTableRegister(operation);
                return;
            case 4:
                ushort status = (ushort)((ushort)_state.Registers.Status | FixedStatus);
                if (WriteOperand(word: true, status)) { Finish(OperandIsRegister ? 2 : 3); }
                return;
            case 6:
                if (!CheckMostPrivileged() || !ReadOperand(word: true, out ushort loaded)) { return; }
                SetMachineStatus(loaded);
                Finish(OperandIsRegister ? 3 : 2);
                return;
            default:
                InvalidOpcode();
                return;
        }
    }

    // Only RESET leaves protected mode.
    private void SetMachineStatus(ushort value) =>
        _state.Registers.Status = (I80286MachineStatus)(value & ~FixedStatus)
            | _state.Registers.Status & I80286MachineStatus.ProtectionEnable;

    // Moves a table register's six bytes, of which the last means nothing: it is stored as $FF.
    private void MoveTableRegister(int operation)
    {
        bool loads = operation >= 2;
        bool isInterrupt = (operation & 1) != 0;
        ref I80286TableRegister table = ref _state.Registers.GlobalTable;
        if (isInterrupt) { table = ref _state.Registers.InterruptTable; }
        if (loads && !CheckMostPrivileged()) { return; }
        if (!LocateOperand()) { return; }
        ushort second = (ushort)(_offset + 2);
        ushort third = (ushort)(_offset + 4);
        if (!loads)
        {
            if (WriteSegment(_segment, _offset, word: true, table.Limit)
                && WriteSegment(_segment, second, word: true, (ushort)table.Base)
                && WriteSegment(_segment, third, word: true, (ushort)(table.Base >> 16 | 0xFF00)))
            {
                Finish(isInterrupt ? 9 : 8);
            }

            return;
        }

        if (PostSegmentRead(_segment, _offset, word: true, out int limitStep)
            && PostSegmentRead(_segment, second, word: true, out int lowStep)
            && PostSegmentRead(_segment, third, word: true, out int highStep)
            && Take(limitStep, out ushort limit)
            && Take(lowStep, out ushort low)
            && Take(highStep, out ushort high))
        {
            table = new((uint)(high & 0xFF) << 16 | low, limit);
            Finish(isInterrupt ? 4 : 3);
        }
    }

    // LAR and LSL. No selector faults: ZF says whether there was something to load.
    private void LoadDescriptorPart(bool isLimit)
    {
        if (!ReadOperand(word: true, out ushort selector)
            || !ReadVisible(selector, out I80286Descriptor descriptor, out bool visible))
        {
            return;
        }

        // A gate has no limit.
        if (isLimit && descriptor.Type is 0 or (>= I80286Descriptor.CallGate and < 0x10)) { visible = false; }

        // Possible follow-up: on an Intel N80286-12 LAR clears ZF for interrupt and trap gates (SPK286, section 10). The
        // 80286 Programmer's Reference Manual names no such exception.
        SetZero(visible);
        if (visible)
        {
            _state.Registers.Words[RegisterField] = isLimit ? descriptor.Limit : (ushort)(descriptor.Access << 8);
        }

        Finish(OperandIsRegister ? 6 : 4);
    }

    // Reads a descriptor, and finds whether the program and its selector may see it.
    private bool ReadVisible(ushort selector, out I80286Descriptor descriptor, out bool visible)
    {
        descriptor = default;
        visible = false;
        if (IsNull(selector) || !FindDescriptor(selector, out uint address)) { return true; }
        if (!ReadDescriptorAt(address, selector, out descriptor)) { return false; }
        visible = descriptor.IsConforming || descriptor.Allows(_state.Registers.Level);
        return true;
    }

    // ARPL gives a selector at least the requested level another has.
    private void AdjustRequestedLevel()
    {
        if (!IsProtected)
        {
            InvalidOpcode();
            return;
        }

        // A selector that doesn't change isn't written, so its segment needn't be writable: the Programmer's Reference
        // Manual's page on ARPL has it fault only for a result in such a segment, and test286.asm expects no fault.
        if (!ReadOperand(word: true, out ushort selector, I80286Lock.Continues)) { return; }
        int level = _state.Registers.Words[RegisterField] & 3;
        bool changes = (selector & 3) < level;
        SetZero(changes);
        if (changes && !WriteBack(word: true, (ushort)(selector & 0xFFFC | level))) { return; }
        Finish(OperandIsRegister ? 10 : 7);
    }

    private void SetZero(bool isSet) => SetFlags(I80286Flags.Zero, When(isSet, I80286Flags.Zero));
}
