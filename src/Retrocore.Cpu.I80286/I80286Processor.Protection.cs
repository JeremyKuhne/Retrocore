// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// Protected mode's segments and transfers, whose checks come in the order of the listings in the 80286 Programmer's
// Reference Manual's appendix B. The pauses make the totals of its clock counts; where the bus cycles fall among them is
// a guess.
public sealed partial class I80286Processor<TBus>
{
    private const byte DoubleFault = 8;
    private const byte InvalidTask = 10;
    private const byte NotPresent = 11;
    private const byte StackFault = 12;
    private const byte GeneralProtection = 13;

    // The clocks that make the manual's totals.
    private const int JumpClocks = 8;
    private const int CallClocks = 7;
    private const int JumpGateClocks = 15;
    private const int CallGateClocks = 14;
    private const int InnerGateClocks = 37;
    private const int InnerCopyClocks = 39;
    private const int ReturnClocks = 4;
    private const int OuterReturnClocks = 20;
    private const int InterruptReturnClocks = 7;
    private const int OuterInterruptReturnClocks = 17;
    private const int InterruptClocks = 11;
    private const int InnerInterruptClocks = 31;
    private const int JumpTaskClocks = 64;
    private const int CallTaskClocks = 66;
    private const int JumpTaskGateClocks = 61;
    private const int CallTaskGateClocks = 63;
    private const int InterruptTaskClocks = 48;
    private const int ReturnTaskClocks = 49;

    // Set in the error codes of faults met while entering the handler of an interrupt the program didn't cause.
    private int _external;

    private static bool IsNull(int selector) => (selector & 0xFFFC) == 0;

    // The pause of a far JMP or CALL, which is shorter when the target comes from memory.
    private bool PauseTransfer(int clocks) => Pause(_state.Instruction.Opcode == 0xFF ? clocks - 3 : clocks);

    // The pause of a CALL to a more privileged level. The first parameter overlaps more of it than the others.
    private bool PauseInner(int parameters)
    {
        bool fromMemory = _state.Instruction.Opcode == 0xFF;
        return Pause(parameters switch
        {
            0 => fromMemory ? InnerGateClocks - 5 : InnerGateClocks,
            1 => fromMemory ? InnerCopyClocks - 2 : InnerCopyClocks,
            _ => fromMemory ? InnerCopyClocks : InnerCopyClocks + 2
        });
    }

    private bool FaultSelector(byte vector, int selector) => Fault(vector, (selector & 0xFFFC) | _external);

    // Finds a selector's descriptor, and reports whether its table is that long.
    private bool FindDescriptor(ushort selector, out uint address)
    {
        int offset = selector & 0xFFF8;
        bool isLocal = (selector & 4) != 0;
        I80286SegmentRegister local = _state.Registers.LocalTable;
        int limit = !isLocal ? _state.Registers.GlobalTable.Limit : local.IsValid ? local.Limit : -1;
        address = (isLocal ? local.Base : _state.Registers.GlobalTable.Base) + (uint)offset;
        // Possible follow-up: SPK286 (section 10) saw an Intel N80286-12 accept selector $100 with a GDT limit of $105,
        // though its descriptor ends at $107. Which byte the chip compares isn't settled.
        return offset + 7 <= limit;
    }

    private bool ReadDescriptor(ushort selector, byte vector, out I80286Descriptor descriptor)
    {
        if (FindDescriptor(selector, out uint address)) { return ReadDescriptorAt(address, selector, out descriptor); }
        descriptor = default;
        return FaultSelector(vector, selector);
    }

    // Reads a descriptor's three words. The bus stays locked to the cycle after them, which may mark the descriptor.
    private bool ReadDescriptorAt(uint address, ushort selector, out I80286Descriptor descriptor)
    {
        descriptor = default;
        if (!PostRead(address & AddressMask, word: true, out int first, I80286Lock.Automatic)
            || !PostRead(address + 2 & AddressMask, word: true, out int second, I80286Lock.Automatic)
            || !PostRead(address + 4 & AddressMask, word: true, out int third, I80286Lock.Automatic)
            || !Take(first, out ushort limit)
            || !Take(second, out ushort low)
            || !Take(third, out ushort high))
        {
            return false;
        }

        descriptor = new(selector, address, (uint)(high & 0xFF) << 16 | low, limit, (byte)(high >> 8));
        return true;
    }

    private bool WriteAccess(uint address, int access) =>
        Post(I80286BusCycle.MemoryWrite, address + 5 & AddressMask, word: false, (ushort)access);

    // Sets the descriptor's accessed bit, or ends the bus's lock when it is set.
    private bool MarkAccessed(in I80286Descriptor descriptor)
    {
        if ((descriptor.Access & 1) == 0) { return WriteAccess(descriptor.Address, descriptor.Access | 1); }
        if (_step == _state.StepCount)
        {
            _state.Log[_state.StepCount++] = 0;
            ReleaseBus();
        }

        _step++;
        return true;
    }

    private bool LoadSegment(int segment, ushort selector)
    {
        if (!IsProtected)
        {
            _state.Registers.Segments[segment] = RealSegment(selector);
            return true;
        }

        if (segment == SS)
        {
            if (!ReadStackSegment(selector, _state.Registers.Level, GeneralProtection, out I80286SegmentRegister stack))
            {
                return false;
            }

            _state.Registers.Segments[SS] = stack;
        }
        else if (!LoadDataSegment(segment, selector, GeneralProtection))
        {
            return false;
        }

        return Pause(OperandIsRegister ? 7 : 6);
    }

    // Loads DS or ES. A null selector is no fault until something uses it.
    private bool LoadDataSegment(int segment, ushort selector, byte vector)
    {
        if (IsNull(selector))
        {
            _state.Registers.Segments[segment] = new(selector, 0, 0, 0);
            return true;
        }

        if (!ReadDescriptor(selector, vector, out I80286Descriptor descriptor)) { return false; }
        if (!descriptor.IsReadable || (!descriptor.IsConforming && !descriptor.Allows(_state.Registers.Level)))
        {
            return FaultSelector(vector, selector);
        }

        if (!descriptor.IsPresent) { return FaultSelector(NotPresent, selector); }
        if (!MarkAccessed(descriptor)) { return false; }
        _state.Registers.Segments[segment] = descriptor.Load(selector);
        return true;
    }

    // Reads and checks the stack segment for a privilege level.
    private bool ReadStackSegment(ushort selector, int level, byte vector, out I80286SegmentRegister stack)
    {
        stack = default;
        if (IsNull(selector)) { return FaultSelector(vector, 0); }
        if (!ReadDescriptor(selector, vector, out I80286Descriptor descriptor)) { return false; }
        if (descriptor.RequestedLevel != level || !descriptor.IsWritable || descriptor.Level != level)
        {
            return FaultSelector(vector, selector);
        }

        if (!descriptor.IsPresent) { return FaultSelector(StackFault, selector); }
        if (!MarkAccessed(descriptor)) { return false; }
        stack = descriptor.Load(selector);
        return true;
    }

    // JMP and CALL to another segment, a gate or a task.
    private void JumpProtected(ushort selector, ushort offset, bool calls)
    {
        if (IsNull(selector))
        {
            FaultSelector(GeneralProtection, 0);
            return;
        }

        if (!ReadDescriptor(selector, GeneralProtection, out I80286Descriptor target)) { return; }
        int level = _state.Registers.Level;
        if (target.IsCode)
        {
            if (target.IsConforming ? target.Level > level : target.RequestedLevel > level || target.Level != level)
            {
                FaultSelector(GeneralProtection, selector);
            }
            else if (!target.IsPresent)
            {
                FaultSelector(NotPresent, selector);
            }
            else if (PauseTransfer(calls ? CallClocks : JumpClocks))
            {
                EnterCode(target, offset, calls);
            }

            return;
        }

        if (target.Type is not (I80286Descriptor.AvailableTask or I80286Descriptor.CallGate or I80286Descriptor.TaskGate)
            || !target.Allows(level)
            || (target.Type == I80286Descriptor.AvailableTask && (selector & 4) != 0))
        {
            FaultSelector(GeneralProtection, selector);
            return;
        }

        if (!target.IsPresent)
        {
            FaultSelector(NotPresent, selector);
            return;
        }

        byte stage = calls ? InNestedTask : InNewTask;
        switch (target.Type)
        {
            case I80286Descriptor.AvailableTask:
                if (PauseTransfer(calls ? CallTaskClocks : JumpTaskClocks)) { SwitchTask(target, stage); }
                return;
            case I80286Descriptor.TaskGate:
                if (ReadTask(target.GateSelector, out I80286Descriptor task)
                    && PauseTransfer(calls ? CallTaskGateClocks : JumpTaskGateClocks))
                {
                    SwitchTask(task, stage);
                }

                return;
            default:
                EnterCallGate(target, calls);
                return;
        }
    }

    private void EnterCallGate(in I80286Descriptor gate, bool calls)
    {
        ushort selector = gate.GateSelector;
        if (!ReadGateCode(selector, out I80286Descriptor code)) { return; }
        int level = _state.Registers.Level;
        bool changesLevel = !code.IsConforming && code.Level != level;
        if (changesLevel && !calls)
        {
            FaultSelector(GeneralProtection, selector);
            return;
        }

        if (!code.IsPresent)
        {
            FaultSelector(NotPresent, selector);
            return;
        }

        if (!changesLevel)
        {
            if (PauseTransfer(calls ? CallGateClocks : JumpGateClocks)) { EnterCode(code, gate.GateOffset, calls); }
            return;
        }

        int count = gate.WordCount;
        I80286SegmentRegister outer = _state.Registers.Segments[SS];
        ushort outerPointer = _state.Registers.Words[SP];
        ushort oldCode = _state.Registers.Segments[CS].Selector;
        ushort next = _state.Registers.IP;
        if (!SwitchStack(code.Level, 4 + count)
            || !CheckTarget(code, gate.GateOffset)
            || !PauseInner(count)
            || !Push(outer.Selector)
            || !Push(outerPointer))
        {
            return;
        }

        // The bus unit takes the next read while the last word waits to be written.
        int step = 0;
        for (int index = count - 1; index >= -1; index--)
        {
            int last = step;
            ushort offset = (ushort)(outerPointer + 2 * index);
            if (index >= 0
                && (!CheckAccess(outer, isStack: true, offset, word: true, writes: false)
                    || !PostRead(outer.Base + offset & AddressMask, word: true, out step)))
            {
                return;
            }

            if (index < count - 1 && (!Take(last, out ushort parameter) || !Push(parameter))) { return; }
        }

        if (!Push(oldCode) || !Push(next)) { return; }
        _state.Registers.Level = (byte)code.Level;
        LoadCode(code, gate.GateOffset);
    }

    // Reads the code segment a gate leads to, at the program's level or a more privileged one.
    private bool ReadGateCode(ushort selector, out I80286Descriptor code)
    {
        code = default;
        if (IsNull(selector)) { return FaultSelector(GeneralProtection, 0); }
        if (!ReadDescriptor(selector, GeneralProtection, out code)) { return false; }
        return (code.IsCode && code.Level <= _state.Registers.Level) || FaultSelector(GeneralProtection, selector);
    }

    // Goes to the stack the Task State Segment gives for a more privileged level, once it is known to have room.
    private bool SwitchStack(int level, int words)
    {
        I80286SegmentRegister task = _state.Registers.Task;
        int entry = 2 + 4 * level;
        if (!task.IsValid || entry + 3 > task.Limit) { return FaultSelector(InvalidTask, task.Selector); }
        if (!PostRead(task.Base + (uint)entry & AddressMask, word: true, out int first)
            || !PostRead(task.Base + (uint)entry + 2 & AddressMask, word: true, out int second)
            || !Take(first, out ushort pointer)
            || !Take(second, out ushort selector)
            || !ReadStackSegment(selector, level, InvalidTask, out I80286SegmentRegister stack))
        {
            return false;
        }

        _state.Registers.Segments[SS] = stack;
        _state.Registers.Words[SP] = pointer;
        return CheckPush(words);
    }

    private bool CheckTarget(in I80286Descriptor code, ushort offset) =>
        offset <= code.Limit || Fault(GeneralProtection, 0);

    private void EnterCode(in I80286Descriptor code, ushort offset, bool calls)
    {
        ushort old = _state.Registers.Segments[CS].Selector;
        ushort next = _state.Registers.IP;
        if ((calls && !CheckPush(2))
            || !CheckTarget(code, offset)
            || (calls && (!Push(old) || !Push(next))))
        {
            return;
        }

        LoadCode(code, offset);
    }

    // Goes to a code segment that has passed its checks, at the level the program now has.
    private void LoadCode(in I80286Descriptor code, ushort offset)
    {
        if (!MarkAccessed(code)) { return; }
        _state.Registers.Segments[CS] = code.Load(code.Selector & 0xFFFC | _state.Registers.Level);
        Jump(offset);
    }

    // The rest of RET and IRET, which have taken the return address, and IRET the flags, off the stack.
    private void ReturnProtected(ushort selector, ushort offset, ushort extra, ushort? flags)
    {
        int level = _state.Registers.Level;
        int target = selector & 3;
        if (target < level)
        {
            FaultSelector(GeneralProtection, selector);
            return;
        }

        // The outer level's stack pointer must be there before anything looks at the code segment.
        ushort outer = (ushort)(_state.Registers.Words[SP] + extra);
        if (target != level
            && (!CheckAccess(SS, outer, word: true, writes: false)
                || !CheckAccess(SS, (ushort)(outer + 2), word: true, writes: false)))
        {
            return;
        }

        if (IsNull(selector))
        {
            FaultSelector(GeneralProtection, 0);
            return;
        }

        if (!ReadDescriptor(selector, GeneralProtection, out I80286Descriptor code)) { return; }
        if (!code.IsCode || (code.IsConforming ? code.Level > target : code.Level != target))
        {
            FaultSelector(GeneralProtection, selector);
            return;
        }

        if (!code.IsPresent)
        {
            FaultSelector(NotPresent, selector);
            return;
        }

        _state.Registers.Words[SP] += extra;
        if (target == level)
        {
            if (!CheckTarget(code, offset) || !Pause(flags is null ? ReturnClocks : InterruptReturnClocks)) { return; }
        }
        else
        {
            // The outer level's stack, which gives up the same words as the inner one's.
            if (!PostPop(out int first)
                || !PostPop(out int second)
                || !Take(first, out ushort pointer)
                || !Take(second, out ushort stackSelector)
                || !ReadStackSegment(stackSelector, target, GeneralProtection, out I80286SegmentRegister stack)
                || !CheckTarget(code, offset)
                || !Pause(flags is null ? OuterReturnClocks : OuterInterruptReturnClocks))
            {
                return;
            }

            _state.Registers.Segments[SS] = stack;
            _state.Registers.Words[SP] = (ushort)(pointer + extra);
        }

        // The level the program leaves says which flags it may change.
        if (flags is ushort image)
        {
            LoadFlags(image);
            _state.NmiMasked = false;
        }

        _state.Registers.Level = (byte)target;
        if (target != level)
        {
            HideSegment(ES);
            HideSegment(DS);
        }

        LoadCode(code, offset);
    }

    // Empties a segment register whose segment the outer level may not use.
    private void HideSegment(int segment)
    {
        ref I80286SegmentRegister register = ref _state.Registers.Segments[segment];
        bool conforms = (register.Access & 0x1C) == 0x1C;
        if (!register.IsValid || (!conforms && (register.Access >> 5 & 3) < _state.Registers.Level))
        {
            register = default;
        }
    }

    // Goes through the interrupt descriptor table's gate to an interrupt's handler. An interrupt the program asks for
    // needs a gate that allows its level.
    private void EnterProtected(byte vector, int error)
    {
        bool isInstruction = _state.Operation == I80286Operation.Instruction;
        int entry = vector * 8;
        int gateError = entry + 2;
        I80286TableRegister table = _state.Registers.InterruptTable;
        if (entry + 7 > table.Limit)
        {
            Fault(GeneralProtection, gateError | _external);
            return;
        }

        if (!ReadDescriptorAt(table.Base + (uint)entry, 0, out I80286Descriptor gate)) { return; }
        if (gate.Type is < I80286Descriptor.TaskGate or > I80286Descriptor.TrapGate
            || (isInstruction && gate.Level < _state.Registers.Level))
        {
            Fault(GeneralProtection, gateError | _external);
            return;
        }

        if (!gate.IsPresent)
        {
            Fault(NotPresent, gateError | _external);
            return;
        }

        ushort selector = gate.GateSelector;
        if (gate.Type == I80286Descriptor.TaskGate)
        {
            if (ReadTask(selector, out I80286Descriptor task) && Pause(InterruptTaskClocks))
            {
                SwitchTask(task, InNestedTask);
            }

            return;
        }

        if (!ReadGateCode(selector, out I80286Descriptor code)) { return; }
        if (!code.IsPresent)
        {
            FaultSelector(NotPresent, selector);
            return;
        }

        ushort flags = PackedFlags;
        ushort oldCode = _state.Registers.Segments[CS].Selector;
        ushort next = _state.Registers.IP;
        int words = error == NoError ? 3 : 4;
        if (!code.IsConforming && code.Level < _state.Registers.Level)
        {
            ushort outer = _state.Registers.Segments[SS].Selector;
            ushort pointer = _state.Registers.Words[SP];
            if (!SwitchStack(code.Level, words + 2)
                || !CheckTarget(code, gate.GateOffset)
                || !Pause(InnerInterruptClocks)
                || !Push(outer)
                || !Push(pointer))
            {
                return;
            }

            _state.Registers.Level = (byte)code.Level;
        }
        else if (!CheckPush(words) || !CheckTarget(code, gate.GateOffset) || !Pause(InterruptClocks))
        {
            return;
        }

        if (!Push(flags) || !Push(oldCode) || !Push(next) || (error != NoError && !Push((ushort)error))) { return; }
        _state.Registers.Flags &= ~(I80286Flags.Trap | I80286Flags.NestedTask);
        if (gate.Type == I80286Descriptor.InterruptGate) { _state.Registers.Flags &= ~I80286Flags.InterruptEnable; }
        LoadCode(code, gate.GateOffset);
    }
}
