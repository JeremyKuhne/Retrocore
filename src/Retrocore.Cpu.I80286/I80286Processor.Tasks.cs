// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// Task switches, step by step as the 80286 Programmer's Reference Manual's appendix B lists them under SWITCH_TASKS.
// Once the old task's state is saved the switch can't be undone, and a fault belongs to the new task.
public sealed partial class I80286Processor<TBus>
{
    // The Task State Segment's offsets (80286 Programmer's Reference Manual, figure 8-1).
    private const uint TaskState = 14;
    private const int TaskSegments = 10;
    private const int TaskLocalTable = 14;
    private const int TaskWords = 15;
    private const int LastSavedByte = 41;
    private const int LastByte = 43;

    // Reads the task a gate leads to, which must be in the global table and free.
    private bool ReadTask(ushort selector, out I80286Descriptor task)
    {
        task = default;
        if ((selector & 4) != 0) { return FaultSelector(GeneralProtection, selector); }
        if (!ReadDescriptor(selector, GeneralProtection, out task)) { return false; }
        if (task.Type != I80286Descriptor.AvailableTask) { return FaultSelector(GeneralProtection, selector); }
        return task.IsPresent || FaultSelector(NotPresent, selector);
    }

    // IRET with NT set: goes back to the task that called this one.
    private void ReturnToTask()
    {
        if (!ReadPhysical(_state.Registers.Task.Base, word: true, out ushort selector)) { return; }
        if ((selector & 4) != 0)
        {
            FaultSelector(InvalidTask, selector);
            return;
        }

        if (!ReadDescriptor(selector, InvalidTask, out I80286Descriptor task)) { return; }
        if (task.Type != I80286Descriptor.BusyTask)
        {
            FaultSelector(InvalidTask, selector);
        }
        else if (!task.IsPresent)
        {
            FaultSelector(NotPresent, selector);
        }
        else if (Pause(ReturnTaskClocks))
        {
            SwitchTask(task, InResumedTask);
        }
    }

    // Saves this task and begins another. The stage says what becomes of NT and of the two busy bits (80286 Programmer's
    // Reference Manual, table 8-2; LoadTaskState has the exception for NT after JMP).
    private void SwitchTask(in I80286Descriptor target, byte stage)
    {
        ref I80286RegisterFile registers = ref _state.Registers;
        I80286SegmentRegister old = registers.Task;
        const int Busy = 2;
        if (stage != InResumedTask && !WriteAccess(target.Address, target.Access | Busy)) { return; }
        if (!old.IsValid || old.Limit < LastSavedByte)
        {
            FaultSelector(InvalidTask, target.Selector);
            return;
        }

        ushort flags = PackedFlags;
        if (stage == InResumedTask) { flags &= unchecked((ushort)~I80286Flags.NestedTask); }
        uint address = old.Base + TaskState;
        if (!SaveWord(ref address, registers.IP) || !SaveWord(ref address, flags)) { return; }
        for (int index = AX; index <= DI; index++)
        {
            if (!SaveWord(ref address, registers.Words[index])) { return; }
        }

        for (int index = ES; index <= DS; index++)
        {
            if (!SaveWord(ref address, registers.Segments[index].Selector)) { return; }
        }

        bool written = stage == InNestedTask
            ? Post(I80286BusCycle.MemoryWrite, target.Base, word: true, old.Selector)
            : WriteAccess(registers.GlobalTable.Base + (uint)(old.Selector & 0xFFF8), old.Access & ~Busy);

        if (!written) { return; }
        registers.Task = new(target.Selector, target.Base, target.Limit, (byte)(target.Access | Busy));
        if (stage == InResumedTask) { _state.NmiMasked = false; }
        Commit(stage);
        ContinueTask();
    }

    private bool SaveWord(ref uint address, ushort value)
    {
        uint place = address & AddressMask;
        address += 2;
        return Post(I80286BusCycle.MemoryWrite, place, word: true, value);
    }

    // What runs after a task switch has committed the old task's end.
    private void ContinueTask()
    {
        if (_state.Stage != WithTaskState && !LoadTaskState()) { return; }
        LoadTaskSegments();
    }

    // Loads every register from the new task's state, the segment registers without their descriptors.
    private bool LoadTaskState()
    {
        ref I80286RegisterFile registers = ref _state.Registers;
        I80286SegmentRegister task = registers.Task;
        // Possible follow-up: the 80286 Programmer's Reference Manual (section 8.2) has the error code name the bad TSS.
        // SPK286 (section 10) saw an Intel N80286-12 name the outgoing one, but doesn't know what becomes of its busy bit.
        if (task.Limit < LastByte) { return FaultSelector(InvalidTask, task.Selector); }

        int first = _step;
        for (int index = 0; index < TaskWords; index++)
        {
            uint address = task.Base + TaskState + 2 * (uint)index & AddressMask;
            if (!PostRead(address, word: true, out _)) { return false; }
        }

        Span<ushort> words = stackalloc ushort[TaskWords];
        for (int index = 0; index < TaskWords; index++)
        {
            if (!Take(first + index, out words[index])) { return false; }
        }

        registers.IP = words[0];
        registers.Flags = (I80286Flags)words[1] & AllFlags;

        // After JMP, NT is what the new task's state says. The manual's table 8-2 has it cleared, but its SWITCH_TASKS
        // doesn't, and neither does an Intel N80286-12 (SPK286).
        if (_state.Stage == InNestedTask) { registers.Flags |= I80286Flags.NestedTask; }

        for (int index = AX; index <= DI; index++) { registers.Words[index] = words[2 + index]; }
        for (int index = ES; index <= DS; index++)
        {
            registers.Segments[index] = new(words[TaskSegments + index], 0, 0, 0);
        }

        registers.LocalTable = new(words[TaskLocalTable], 0, 0, 0);
        registers.Level = (byte)(registers.Segments[CS].Selector & 3);
        registers.Status |= I80286MachineStatus.TaskSwitched;
        _state.Trapping = false;
        Commit(WithTaskState);
        return true;
    }

    // Loads the descriptors of the new task's local table and segments. One that is loaded stays when the next faults.
    private void LoadTaskSegments()
    {
        ref I80286RegisterFile registers = ref _state.Registers;
        ref I80286RegisterFile checkpoint = ref _state.Checkpoint;
        ushort localSelector = registers.LocalTable.Selector;
        if (!IsNull(localSelector))
        {
            if (!ReadLocalTable(localSelector, InvalidTask, InvalidTask, out I80286SegmentRegister table)) { return; }
            registers.LocalTable = table;
            checkpoint.LocalTable = table;
        }

        int level = registers.Level;
        if (!ReadStackSegment(registers.Segments[SS].Selector, level, InvalidTask, out I80286SegmentRegister stack))
        {
            return;
        }

        registers.Segments[SS] = stack;
        checkpoint.Segments[SS] = stack;

        ushort selector = registers.Segments[CS].Selector;
        if (IsNull(selector))
        {
            FaultSelector(InvalidTask, selector);
            return;
        }

        if (!ReadDescriptor(selector, InvalidTask, out I80286Descriptor code)) { return; }
        if (!code.IsCode || (code.IsConforming ? code.Level > level : code.Level != level))
        {
            FaultSelector(InvalidTask, selector);
            return;
        }

        if (!code.IsPresent)
        {
            FaultSelector(NotPresent, selector);
            return;
        }

        if (!MarkAccessed(code)) { return; }
        registers.Segments[CS] = code.Load(selector);
        checkpoint.Segments[CS] = registers.Segments[CS];

        if (!LoadDataSegment(DS, registers.Segments[DS].Selector, InvalidTask)) { return; }
        checkpoint.Segments[DS] = registers.Segments[DS];
        if (!LoadDataSegment(ES, registers.Segments[ES].Selector, InvalidTask)) { return; }
        checkpoint.Segments[ES] = registers.Segments[ES];

        // The handler of an exception with an error code finds it on its own stack.
        bool hasError = _state.Operation == I80286Operation.Interrupt && _state.HasErrorCode;
        if (hasError && !Push(_state.ErrorCode)) { return; }
        JumpNear(registers.IP);
    }

    // Reads and checks a Local Descriptor Table's descriptor, which must be in the global table.
    private bool ReadLocalTable(ushort selector, byte vector, byte absent, out I80286SegmentRegister table)
    {
        table = default;
        if ((selector & 4) != 0) { return FaultSelector(vector, selector); }
        if (!ReadDescriptor(selector, vector, out I80286Descriptor descriptor)) { return false; }
        if (descriptor.Type != I80286Descriptor.LocalTable) { return FaultSelector(vector, selector); }
        if (!descriptor.IsPresent) { return FaultSelector(absent, selector); }
        table = new(selector, descriptor.Base, descriptor.Limit, descriptor.Access);
        return true;
    }
}
