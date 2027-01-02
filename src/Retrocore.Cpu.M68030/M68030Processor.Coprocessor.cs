// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using static Retrocore.Cpu.M68030.M68030StatusBits;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // The vectors that the coprocessor asks for are its own business; FMOVE's exceptions after its store have a frame
    // of this format (figure 10-43).
    private const uint MidInstructionFormat = 9;
    private const int MidInstructionFrame = 20;

    // The addressing modes that an instruction allows: a bit for each mode, and from bit 7 for each register of mode 7.
    private const uint ControlAlterableModes = 0b0001_1110_0100;
    private const uint ControlModes = ControlAlterableModes | 0b0110_0000_0000;
    private const uint AlterableMemoryModes = ControlAlterableModes | 0b0001_1000;
    private const uint MemoryModes = ControlModes | 0b1000_0001_1000;
    private const uint PostincrementModes = 1 << PostincrementMode;
    private const uint PredecrementModes = 1 << PredecrementMode;
    private const uint DataRegisterModes = 1 << DataDirect;
    private const uint AddressRegisterModes = 1 << AddressDirect;

    // Of an extended number.
    private const int NumberLongs = 3;

    // The clocks of a condition or a move of control registers that overlap the last operation (tables 8-6 and 8-7).
    private const int InstructionOverlap = 6;

    private readonly M68882? _coprocessor;

    /// <summary>
    ///  Gets the floating-point coprocessor, or null if the machine has none.
    /// </summary>
    public M68882? Coprocessor => _coprocessor;

    // Whether the instruction goes on after a bus fault, so that what comes before its first operand cycle is done.
    private bool GoesOn => _replay != 0 || _progress != 0 || _partialCount != 0;

    // With the trace of every instruction, and not that of changes of flow (MC68030UM 10.5.2.5).
    private bool IsTraced => (_tracedBy & TraceAll) != 0;

    // The instructions of coprocessors other than the memory management unit, of which only the floating-point one can
    // be there. The F-line exception is for the others.
    private void ExecuteCoprocessor(uint opcode)
    {
        uint type = (opcode >> 6) & 7;
        if (type is 4 or 5 && !IsPrivileged()) { return; }

        const uint FloatingPoint = 1;
        if ((opcode >> 9 & 7) != FloatingPoint || _coprocessor is not { } chip || type >= 6)
        {
            TakeUnimplemented(LineFVector);
            return;
        }

        if (!GoesOn && MustPoll(chip, opcode, type)) { return; }

        switch (type)
        {
            case 0:
                OperateOnCoprocessor(chip, opcode);
                break;
            case 1:
                TestCoprocessor(chip, opcode);
                break;
            case 4:
                SaveCoprocessor(chip, opcode);
                break;
            case 5:
                RestoreCoprocessor(chip, opcode);
                break;
            default:
                BranchOnCoprocessor(chip, opcode);
                break;
        }
    }

    // An instruction that has long to wait for the coprocessor asks it again and again, and takes interrupts between
    // (MC68881/MC68882UM 8.3). Here it starts over, and the last of the wait is the instruction's own.
    private bool MustPoll(M68882 chip, uint opcode, uint type)
    {
        // Longer than any part of an instruction that runs beside the last one.
        const int LongestHead = 72;
        const int PollClocks = 40;
        long rest = chip.FreeAt - _clocks - LongestHead;
        if (rest <= 0 || type == 5) { return false; }

        // FMOVE may not have to wait.
        if (type == 0 && chip.PendingVector == 0)
        {
            uint command = _pc - _pipeAddress >= 4 ? _pipe1 >> 16 : _pipe0 & 0xFFFF;
            if (RunsBeside(chip, command)) { return false; }
        }

        _clocks += Math.Min(rest, PollClocks);
        _tail = 0;
        _isTraced = false;
        _pc = _instruction;
        return true;
    }

    // An instruction's first clocks can overlap the last operation: the second numbers in tables 8-6 to 8-8.
    private void WaitForCoprocessor(M68882 chip, int overlap = 0)
    {
        if (chip.FreeAt <= _clocks + overlap) { return; }

        _clocks = chip.FreeAt - overlap;
        _tail = 0;
    }

    // Whether a command word is that of an FMOVE that the coprocessor does beside its last operation, or would if there
    // were one: one that has nothing to round (table 5-5).
    private static bool IsMove(M68882 chip, uint command)
    {
        M68882Format format = (M68882Format)((command >> 10) & 7);
        return (command >> 13) switch
        {
            0 => (command & 0x7F) == 0 && !chip.RoundsToLess && chip[(int)format].IsOrdinary,
            2 => (command & 0x7F) == 0 && !chip.RoundsToLess && IsReal(format),
            3 => IsReal(format)
                && !(format != M68882Format.Extended && chip.TrapsInexact)
                && chip[(int)(command >> 7) & 7].IsOrdinary,
            _ => false
        };
    }

    private static bool IsReal(M68882Format format) =>
        format is M68882Format.Single or M68882Format.Double or M68882Format.Extended;

    // Whether an FMOVE doesn't have to wait for the last operation: it uses none of its results.
    private bool RunsBeside(M68882 chip, uint command)
    {
        if (!IsMove(chip, command)) { return false; }
        if (chip.FreeAt <= _clocks) { return true; }

        uint used = 1u << (int)((command >> 7) & 7);
        if (command >> 13 == 0) { used |= 1u << (int)((command >> 10) & 7); }
        return (chip.BusyRegisters & used) == 0;
    }

    private static bool HasMode(uint opcode, uint modes)
    {
        int mode = (int)(opcode >> 3) & 7;
        if (mode == OtherMode) { mode += (int)opcode & 7; }
        return ((modes >> mode) & 1) != 0;
    }

    // An operand's address, with its clocks counted.
    private uint CoprocessorAddress(uint opcode, int size)
    {
        uint address = Address((int)(opcode >> 3) & 7, (int)opcode & 7, size);
        Charge(0, 0, M68882Timing.GetAddress(_mode));
        return address;
    }

    // Says how much an instruction has put on the supervisor's stack, which a bus fault's frame then goes under.
    private void SetPushed(uint opcode, int size)
    {
        if ((opcode & 0x3F) == ((PredecrementMode << 3) | 7) && IsSupervisor) { _pushed = (uint)size; }
    }

    // A longword from memory to the coprocessor: a cycle on each side.
    private uint ReadForCoprocessor(uint address, int size, int space)
    {
        _clocks += BusClocks;
        uint value = Read(address, size, space, locked: false);
        _clocks += M68882Timing.TransferClocks / 2;
        return value;
    }

    private void WriteFromCoprocessor(uint address, uint value, int size)
    {
        _clocks += (M68882Timing.TransferClocks / 2) + BusClocks;
        Write(address, value, size);
    }

    // The exception of an earlier instruction, which the next one that can have exceptions takes (6.1).
    private bool TakesPending(M68882 chip)
    {
        uint vector = chip.PendingVector;
        if (GoesOn || vector == 0) { return false; }

        WaitForCoprocessor(chip);
        TakeBeforeInstruction(vector);
        return true;
    }

    // An exception that the coprocessor asks for before an instruction, which runs after it. If the frame can't be
    // written, the instruction runs again and takes it then.
    private void TakeBeforeInstruction(uint vector)
    {
        // Table 8-24's clocks and the start of the instruction, whose four memory cycles are the frame's.
        const int TakeClocks = 22 + 14 - 4;
        _isTraced = false;
        _pc = _instruction;
        _atBoundary = true;
        _step = 0;
        _replay = 0;
        Charge(0, 0, TakeClocks - FrameClocks(4));
        TakeException(vector, _instruction, format: 0);
        _atBoundary = false;
    }

    // The exception of an FMOVE after its store. The instruction is done but for its end, which comes with RTE. If the
    // frame can't be written, the next floating-point instruction takes the exception, and RTE the instruction's trace.
    private void TakeWithinInstruction(uint vector, uint opcode, uint address)
    {
        // Seven cycles for the frame as it is written here, and the vector's.
        const int FrameCycles = 8;
        const int TakeClocks = 32 - 6;
        _isTraced = false;
        _atBoundary = true;
        _step = 0;
        _replay = 0;
        Charge(0, 0, TakeClocks - (FrameCycles * BusClocks));
        uint status = StatusRegister;
        uint system = (_system | Supervisor) & ~(uint)(TraceAll | TraceFlow);
        uint stack = ReadStackPointer(system) - MidInstructionFrame;
        _inTrace = (status & TraceAll) != 0;
        WriteFrame(stack, status, _pc, vector, MidInstructionFormat);
        WriteFrameLong(stack + 0x08, _instruction);
        WriteFrameLong(stack + 0x0C, opcode);
        WriteFrameLong(stack + 0x10, address);
        uint handler = ReadVector(vector);
        _inTrace = false;
        SetSystem(system);
        _registers[A7] = stack;
        Jump(handler);
        _atBoundary = false;
    }

    // RTE to an FMOVE that the coprocessor interrupted. The 68882 still has its exception unless the handler has
    // cleared it, and then it comes again (5.2.2).
    private void ReturnToCoprocessor(uint stack, uint status, uint pc)
    {
        uint instruction = ReadFrame(stack + 0x08, size: 4);
        uint opcode = ReadFrame(stack + 0x0C, size: 4) & 0xFFFF;
        uint address = ReadFrame(stack + 0x10, size: 4);
        const int ReadCycles = 7;
        const int ReturnClocks = 32 - 6;
        Charge(0, 0, ReturnClocks - (ReadCycles * BusClocks));
        _registers[A7] = stack + MidInstructionFrame;
        SetSystem(status);
        ConditionCodes = status;
        Jump(pc);
        uint vector = _coprocessor?.PendingVector ?? 0;
        if (vector != 0)
        {
            _instruction = instruction;
            TakeWithinInstruction(vector, opcode, address);
        }
        else if ((status & TraceAll) != 0)
        {
            _isTraced = false;
            _instruction = instruction;
            TakeTrace();
        }
    }

    private void OperateOnCoprocessor(M68882 chip, uint opcode)
    {
        uint command = FetchWord();
        uint type = command >> 13;
        if (type < 4 && TakesPending(chip)) { return; }

        bool isDone = type switch
        {
            0 => (command & 0x40) == 0 && OperateOnRegisters(chip, command),
            2 when (command >> 10 & 7) == (uint)M68882Format.Other => LoadConstant(chip, command),
            2 => (command & 0x40) == 0 && OperateOnOperand(chip, opcode, command),
            3 => StoreNumber(chip, opcode, command),
            4 or 5 => MoveControlRegisters(chip, opcode, command),
            6 or 7 => MoveDataRegisters(chip, opcode, command),
            _ => false
        };

        if (!isDone) { TakeUnimplemented(LineFVector); }
    }

    private bool OperateOnRegisters(M68882 chip, uint command)
    {
        uint operation = M68882.GetOperation(command);
        bool isBeside = RunsBeside(chip, command);
        (int head, int middle, int tail) = M68882Timing.GetOperation(operation, format: null);
        Charge(0, 0, isBeside ? M68882Timing.GetMove(format: null) : head);
        if (!isBeside) { WaitForCoprocessor(chip); }
        chip.Operate(command, _instruction);
        if (!isBeside) { StartOperation(chip, command, middle, tail); }
        return true;
    }

    private bool LoadConstant(M68882 chip, uint command)
    {
        // Table 8-3.
        Charge(0, 0, 10);
        WaitForCoprocessor(chip);
        chip.LoadConstant(command, _instruction);
        StartOperation(chip, command: 0, middle: 22, tail: 0);
        return true;
    }

    // The processor stays with an operation for its middle, and the coprocessor works on alone for its tail. With trace
    // on, the processor waits for it all.
    private void StartOperation(M68882 chip, uint command, int middle, int tail)
    {
        _clocks += middle;
        chip.FreeAt = _clocks + tail;
        chip.BusyRegisters = M68882.GetResults(command);
        if (IsTraced) { WaitForCoprocessor(chip); }
    }

    private static int SizeOf(M68882Format format) => format switch
    {
        M68882Format.Byte => 1,
        M68882Format.Word => 2,
        M68882Format.Long or M68882Format.Single => 4,
        M68882Format.Double => 8,
        _ => 12
    };

    private bool OperateOnOperand(M68882 chip, uint opcode, uint command)
    {
        M68882Format format = (M68882Format)((command >> 10) & 7);
        int size = SizeOf(format);
        int longs = (size + 3) / 4;
        if (!HasMode(opcode, MemoryModes | (longs == 1 ? DataRegisterModes : 0))) { return false; }

        uint operation = M68882.GetOperation(command);
        bool isBeside = RunsBeside(chip, command);
        (int head, int middle, int tail) = M68882Timing.GetOperation(operation, format);
        if (isBeside) { head = M68882Timing.GetMove(format); }

        uint first;
        uint second = 0;
        uint third = 0;
        if (IsRegister(opcode))
        {
            Charge(0, 0, head - 5);
            first = _registers[(int)opcode & 7];
        }
        else if ((opcode & 0x3F) == ((OtherMode << 3) | ImmediateData))
        {
            first = size < 4 ? FetchWord() : FetchLong();
            if (longs > 1) { second = FetchLong(); }
            if (longs > 2) { third = FetchLong(); }
            Charge(0, 0, head);
        }
        else
        {
            // A packed number's transfer takes longer than its head.
            uint address = CoprocessorAddress(opcode, size);
            int transfer = longs * M68882Timing.TransferClocks;
            _clocks += Math.Max(head - transfer, 0);
            middle -= Math.Max(transfer - head, 0);
            int space = _isProgramAddress ? ProgramSpace : DataSpace;
            first = ReadForCoprocessor(address, Math.Min(size, 4), space);
            if (longs > 1) { second = ReadForCoprocessor(address + 4, size: 4, space); }
            if (longs > 2) { third = ReadForCoprocessor(address + 8, size: 4, space); }
        }

        if (!isBeside) { WaitForCoprocessor(chip); }
        chip.Operate(command, _instruction, first, second, third);
        if (!isBeside) { StartOperation(chip, command, middle, tail); }
        return true;
    }

    private bool StoreNumber(M68882 chip, uint opcode, uint command)
    {
        M68882Format format = (M68882Format)((command >> 10) & 7);
        int size = SizeOf(format);
        int longs = (size + 3) / 4;
        if (!HasMode(opcode, AlterableMemoryModes | (longs == 1 ? DataRegisterModes : 0))) { return false; }

        bool isBeside = RunsBeside(chip, command);

        // The k-factor's seven bits are in the command, or in the data register that it names.
        uint factor = format == M68882Format.Other ? _registers[(int)(command >> 4) & 7] : command;
        M68882Result result = chip.Convert(command, (int)(factor << 25) >> 25);
        const M68882Exceptions OutOfRange = M68882Exceptions.Overflow | M68882Exceptions.Underflow;
        if (!isBeside || (result.Exceptions & OutOfRange) != 0) { WaitForCoprocessor(chip); }

        int clocks = M68882Timing.GetStore(format);
        uint address = 0;
        if (IsRegister(opcode))
        {
            Charge(0, 0, clocks - 2);
            WriteData((int)opcode, result.First, size);
        }
        else
        {
            address = CoprocessorAddress(opcode, size);
            _clocks += clocks - (longs * M68882Timing.TransferClocks);
            SetPushed(opcode, size);
            WriteFromCoprocessor(address, result.First, Math.Min(size, 4));
            if (longs > 1) { WriteFromCoprocessor(address + 4, result.Second, size: 4); }
            if (longs > 2) { WriteFromCoprocessor(address + 8, result.Third, size: 4); }
            _pushed = 0;
        }

        chip.FinishStore(result, command, _instruction);
        uint vector = chip.PendingVector;
        if (vector != 0) { TakeWithinInstruction(vector, opcode, address); }
        return true;
    }

    // FMOVE and FMOVEM of FPCR, FPSR and FPIAR, which are in this order in memory.
    private bool MoveControlRegisters(M68882 chip, uint opcode, uint command)
    {
        // The manual reserves a list without a register (table 4-17). Here it is the last one.
        uint list = (command >> 10) & 7;
        if (list == 0) { list = 1; }
        int count = BitOperations.PopCount(list);
        bool stores = (command & 0x2000) != 0;
        uint modes = stores ? AlterableMemoryModes : MemoryModes;
        if (count == 1) { modes |= DataRegisterModes | (list == 1 ? AddressRegisterModes : 0); }
        if (!HasMode(opcode, modes)) { return false; }

        // Table 8-6, which is for the 68881: the 68882 takes two clocks more.
        const int Further = 2;
        WaitForCoprocessor(chip, InstructionOverlap);
        chip.Use();
        int direct = (int)opcode & 15;
        if ((opcode & 0x3F) < 16)
        {
            Charge(0, 0, (stores ? 31 : 28) + Further);
            if (stores)
            {
                _registers[direct] = GetControlRegister(chip, list);
            }
            else
            {
                SetControlRegister(chip, list, _registers[direct]);
            }

            return true;
        }

        Span<uint> values = stackalloc uint[3];
        if ((opcode & 0x3F) == ((OtherMode << 3) | ImmediateData))
        {
            for (int i = 0; i < count; i++) { values[i] = FetchLong(); }

            Charge(0, 0, (count == 1 ? 30 : 25 + (count * M68882Timing.TransferClocks)) + Further);
        }
        else
        {
            uint address = CoprocessorAddress(opcode, count * 4);
            _clocks += 27 + Further;
            if (stores)
            {
                SetPushed(opcode, count * 4);
                for (uint register = 4; register != 0; register >>= 1)
                {
                    if ((list & register) == 0) { continue; }

                    WriteFromCoprocessor(address, GetControlRegister(chip, register), size: 4);
                    address += 4;
                }

                _pushed = 0;
                return true;
            }

            int space = _isProgramAddress ? ProgramSpace : DataSpace;
            for (int i = 0; i < count; i++) { values[i] = ReadForCoprocessor(address + ((uint)i * 4), size: 4, space); }
        }

        int next = 0;
        for (uint register = 4; register != 0; register >>= 1)
        {
            if ((list & register) != 0) { SetControlRegister(chip, register, values[next++]); }
        }

        return true;
    }

    private static uint GetControlRegister(M68882 chip, uint register) => register switch
    {
        4 => chip.Control,
        2 => chip.Status,
        _ => chip.InstructionAddress
    };

    private static void SetControlRegister(M68882 chip, uint register, uint value)
    {
        switch (register)
        {
            case 4:
                chip.Control = value;
                break;
            case 2:
                chip.Status = value;
                break;
            default:
                chip.InstructionAddress = value;
                break;
        }
    }

    // FMOVEM of the data registers. What is done already, if a bus fault stopped the instruction, is in _progress, which
    // counts longwords. A register's longwords go straight into it, so a handler that saves the registers keeps those
    // of one that isn't complete.
    private bool MoveDataRegisters(M68882 chip, uint opcode, uint command)
    {
        bool stores = (command & 0x2000) != 0;
        uint modes = stores ? ControlAlterableModes | PredecrementModes : ControlModes | PostincrementModes;
        if (!HasMode(opcode, modes)) { return false; }

        // The list's top bit is the first register to go: FP0, or FP7 in the order for predecrement.
        bool isDynamic = (command & 0x800) != 0;
        bool ascends = (command & 0x1000) != 0;
        uint list = (isDynamic ? _registers[(int)(command >> 4) & 7] : command) & 0xFF;
        int mode = (int)(opcode >> 3) & 7;
        ref uint register = ref _registers[8 + ((int)opcode & 7)];
        bool descends = mode == PredecrementMode;
        const int Size = NumberLongs * 4;
        uint address;
        if (descends || mode == PostincrementMode)
        {
            _mode = M68030AddressTiming.Predecrement;
            _isProgramAddress = false;
            address = register;
            Charge(0, 0, M68882Timing.GetAddress(_mode));
        }
        else
        {
            address = CoprocessorAddress(opcode, Size);
        }

        // Table 8-6, and two clocks more for the 68882. A register's clocks without its transfers are 7 or 13.
        WaitForCoprocessor(chip, InstructionOverlap);
        chip.Use();
        _clocks += (stores ? 37 : 35) + (isDynamic ? 14 : 0) + 2;
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        int done = _progress;
        int count = 0;
        int pushed = 0;
        for (int i = 0; i < 8; i++)
        {
            if ((list & (0x80 >> i)) == 0) { continue; }

            int number = ascends ? i : 7 - i;
            if (descends)
            {
                address -= Size;
                pushed += Size;
                SetPushed(opcode, pushed);
            }

            if (count + NumberLongs > done) { _clocks += stores ? 7 : 13; }
            for (int part = 0; part < NumberLongs; part++)
            {
                if (count++ < done) { continue; }

                uint place = address + ((uint)part * 4);
                if (stores)
                {
                    WriteFromCoprocessor(place, chip.GetRegisterLong(number, part), size: 4);
                }
                else
                {
                    chip.SetRegisterLong(number, part, ReadForCoprocessor(place, size: 4, space));
                }

                FinishRegister(count);
            }

            if (!descends) { address += Size; }
        }

        _pushed = 0;
        if (descends || mode == PostincrementMode) { register = address; }
        return true;
    }

    // The conditions need the last operation's result, and its exception comes before theirs.
    private bool TryTestCondition(M68882 chip, uint predicate, out bool isTrue)
    {
        isTrue = false;
        if (TakesPending(chip)) { return false; }

        WaitForCoprocessor(chip, InstructionOverlap);
        if (chip.TryTest(predicate, _instruction, out isTrue)) { return true; }

        const uint UnorderedVector = 48;
        TakeBeforeInstruction(UnorderedVector);
        return false;
    }

    // FBcc, whose clocks are in table 8-7 like those of the others here.
    private void BranchOnCoprocessor(M68882 chip, uint opcode)
    {
        if (!TryTestCondition(chip, opcode & 0x3F, out bool isTrue)) { return; }

        uint start = _pc;
        uint displacement = (opcode & 0x40) != 0 ? FetchLong() : SignExtendWord(FetchWord());
        Charge(0, 0, isTrue ? 20 : 18);
        if (isTrue) { Jump(start + displacement); }
    }

    // FScc, FDBcc and FTRAPcc.
    private void TestCoprocessor(M68882 chip, uint opcode)
    {
        const uint AllowedModes = AlterableMemoryModes | DataRegisterModes;
        int mode = (int)(opcode >> 3) & 7;
        int register = (int)opcode & 7;
        bool isTrap = mode == OtherMode && register is >= 2 and <= 4;
        if (!isTrap && mode != AddressDirect && !HasMode(opcode, AllowedModes))
        {
            TakeUnimplemented(LineFVector);
            return;
        }

        uint predicate = FetchWord();
        if (!TryTestCondition(chip, predicate, out bool isTrue)) { return; }

        if (isTrap)
        {
            int words = register switch { 2 => 1, 3 => 2, _ => 0 };
            for (int i = 0; i < words; i++) { _ = FetchWord(); }

            if (!isTrue)
            {
                Charge(0, 0, 18 + (words * 2));
                return;
            }

            // Five of the clocks are for cycles that are longer there.
            Charge(0, 0, 39 + (words * 2) - 5 - FrameClocks(6));
            TakeException(TrapOnConditionVector, _pc, format: 2);
            return;
        }

        if (mode == AddressDirect)
        {
            DecrementOnCoprocessor(register, isTrue);
            return;
        }

        uint value = isTrue ? 0xFFu : 0;
        if (mode == DataDirect)
        {
            Charge(0, 0, 18);
            WriteData(register, value, size: 1);
            return;
        }

        // One of the clocks is for a cycle that is longer there.
        uint address = Address(mode, register, size: 1);
        bool changesAddress = mode is PostincrementMode or PredecrementMode;
        int clocks = changesAddress ? (isTrue ? 22 : 21) : 20 + M68882Timing.GetAddress(_mode);
        Charge(0, 0, clocks - 1);
        Write(address, value, size: 1);
    }

    private void DecrementOnCoprocessor(int register, bool isTrue)
    {
        uint start = _pc;
        uint displacement = SignExtendWord(FetchWord());
        if (isTrue)
        {
            Charge(0, 0, 20);
            return;
        }

        uint count = (_registers[register] - 1) & 0xFFFF;
        WriteData(register, count, size: 2);
        if (count == 0xFFFF)
        {
            Charge(0, 0, 24);
            return;
        }

        Charge(0, 0, 20);
        Jump(start + displacement);
    }

    // FSAVE. The coprocessor ends what it does first, and has an idle state to save, or an empty one (6.4.3).
    private void SaveCoprocessor(M68882 chip, uint opcode)
    {
        if (!HasMode(opcode, ControlAlterableModes | PredecrementModes))
        {
            TakeUnimplemented(LineFVector);
            return;
        }

        int longs = chip.IsNull ? 1 : M68882.FrameLongs;
        uint address = CoprocessorAddress(opcode, longs * 4);
        WaitForCoprocessor(chip, overlap: 1);

        // Table 8-8's without the transfers.
        _clocks += 10;
        SetPushed(opcode, longs * 4);
        int done = _progress;
        for (int count = 0; count < longs; count++)
        {
            if (count < done) { continue; }

            // The format word, and then the others from the top down (MC68030UM 10.2.3.3.2).
            int place = count == 0 ? 0 : longs - count;
            uint value = chip.IsNull ? 0 : chip.GetFrameLong(place);
            WriteFromCoprocessor(address + ((uint)place * 4), value, size: 4);
            FinishRegister(count + 1);
        }

        _pushed = 0;
        chip.FinishSave();
    }

    private void RestoreCoprocessor(M68882 chip, uint opcode)
    {
        if (!HasMode(opcode, ControlModes | PostincrementModes))
        {
            TakeUnimplemented(LineFVector);
            return;
        }

        bool increments = ((opcode >> 3) & 7) == PostincrementMode;
        ref uint register = ref _registers[8 + ((int)opcode & 7)];
        uint address;
        if (increments)
        {
            address = register;
            _isProgramAddress = false;
            Charge(0, 0, M68882Timing.GetAddress(M68030AddressTiming.Postincrement));
        }
        else
        {
            address = CoprocessorAddress(opcode, size: 4);
        }

        // Table 8-8's without the transfers.
        _clocks += 15;
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        int done = _progress;
        int longs = M68882.FrameLongs;
        if (done == 0)
        {
            uint format = ReadForCoprocessor(address, size: 4, space) >> 16;
            if (format >> 8 == 0)
            {
                chip.Reset();
                longs = 1;
            }
            else if (format != M68882.IdleFormat)
            {
                // The coprocessor refuses the frame of another version, or of an operation that isn't complete.
                TakeUnimplemented(FormatErrorVector);
                return;
            }
            else
            {
                chip.BeginRestore();
                FinishRegister(1);
            }
        }

        for (int i = Math.Max(done, 1); i < longs; i++)
        {
            chip.SetFrameLong(i, ReadForCoprocessor(address + ((uint)i * 4), size: 4, space));
            FinishRegister(i + 1);
        }

        if (increments) { register = address + ((uint)longs * 4); }
    }
}
