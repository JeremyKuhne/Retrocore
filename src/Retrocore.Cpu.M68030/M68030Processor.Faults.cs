// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68030.M68030StatusBits;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // The special status word's bits (figure 8-9).
    private const uint FaultStageC = 1 << 15;
    private const uint RerunStageC = 1 << 13;
    private const uint RerunStageB = 1 << 12;
    private const uint DataFaulted = 1 << 8;
    private const uint ReadModifyWrite = 1 << 7;
    private const uint ReadCycle = 1 << 6;

    // The long frame, and where this processor keeps an instruction's progress in the parts of it that the manual calls
    // internal registers.
    private const int FaultFrameWords = 46;
    private const uint SpecialStatusOffset = 0x08;
    private const uint PipeOffset = 0x0C;
    private const uint FaultAddressOffset = 0x10;
    private const uint NextInstructionOffset = 0x14;
    private const uint OutputBufferOffset = 0x18;
    private const uint StageBAddressOffset = 0x24;
    private const uint InputBufferOffset = 0x2C;
    private const uint VersionOffset = 0x34;
    private const uint PartialOffset = 0x58;
    private const int KeptSteps = 8;

    // RTE takes only frames with its own version number. The manual doesn't give the chip's.
    private const uint FrameVersion = 1;

    private readonly M68030BusFault _busFault = new();

    // The operand cycles that the instruction has done, and what those that read have read. An instruction that goes on
    // after a bus fault starts over, and takes the first _replay of them from here. MOVEM counts its registers in
    // _progress instead.
    private readonly uint[] _log = new uint[16];
    private int _step;
    private int _replay;
    private int _progress;

    // The address registers that the instruction has changed, and what they were.
    private readonly (int Register, uint Value)[] _undo = new (int, uint)[4];
    private int _undoCount;

    // The part read of an operand in two longwords, whose second one failed.
    private bool _hasPartial;
    private uint _partial;

    // What failed.
    private uint _specialStatus;
    private uint _faultAddress;
    private uint _faultData;
    private bool _isAddressError;

    // Whether an exception between instructions is starting, so that no instruction has to go on.
    private bool _atBoundary;

    // Whether a bus or address error, or a reset, is starting: another one then halts the processor.
    private bool _faultInProgress;

    // Whether RTE has found an instruction to go on with, and from where.
    private bool _resume;
    private int _resumeReplay;
    private int _resumeProgress;

    // A longword of the instruction stream that a handler has put in the frame for the one that failed.
    private bool _hasPatch;
    private uint _patchAddress;
    private uint _patch;

    // Keeps something that an instruction worked out, for when it goes on after a bus fault.
    private uint Remember(uint value)
    {
        if (_step < _replay) { return _log[_step++]; }

        _log[_step++ & 15] = value;
        return value;
    }

    [DoesNotReturn]
    private void DataFault(uint address, int size, int space, bool write, bool locked, uint value)
    {
        _isAddressError = false;
        _faultAddress = address;
        _faultData = value;
        _specialStatus = DataFaulted | ((uint)(size & 3) << 4) | (uint)space;
        if (!write) { _specialStatus |= ReadCycle; }
        if (locked) { _specialStatus |= ReadModifyWrite; }

        throw _busFault;
    }

    // The instruction needs a word whose cycle failed.
    private void InstructionFault()
    {
        if (_hasPatch && (_pc & ~3u) == _patchAddress)
        {
            _hasPatch = false;
            _pipe0 = _patch;
            _pipeReady0 = long.MinValue;
            return;
        }

        _isAddressError = false;
        _clocks = Math.Max(_clocks, _busFree);

        // Both words of a longword come in one cycle.
        _specialStatus = FaultStageC | RerunStageC | ((_pc & 2) == 0 ? RerunStageB : 0);
        _faultAddress = _pc;
        _faultData = 0;
        throw _busFault;
    }

    [DoesNotReturn]
    private void AddressError(uint target)
    {
        _isAddressError = true;
        _specialStatus = RerunStageC | RerunStageB;
        _faultAddress = target;
        _faultData = 0;
        _pc = target;
        throw _busFault;
    }

    // The bus error and address error exceptions. What an instruction had changed is put back, and the frame keeps what
    // it takes to go on.
    private void TakeBusFault()
    {
        bool isPartial = _hasPartial;
        _hasPartial = false;
        _hasPatch = false;
        if (_faultInProgress)
        {
            _halted = true;
            return;
        }

        _faultInProgress = true;
        _stopped = false;
        bool goesOn = !_isAddressError && !_atBoundary;
        if (goesOn)
        {
            SetSystem(_startSystem);
            for (int i = Math.Min(_undoCount, _undo.Length) - 1; i >= 0; i--)
            {
                _registers[_undo[i].Register] = _undo[i].Value;
            }
        }

        _atBoundary = false;
        _undoCount = 0;
        int steps = _step;
        int progress = _progress;
        _step = 0;
        _replay = 0;
        _progress = 0;
        try
        {
            if (goesOn)
            {
                TakeLongFault(steps, progress, isPartial);
            }
            else
            {
                TakeShortFault();
            }
        }
        catch (M68030BusFault)
        {
            _halted = true;
        }
    }

    // The frame for a fault between instructions. An address error is one: what jumped is done.
    private void TakeShortFault()
    {
        uint status = StatusRegister;
        uint system = (_system | Supervisor) & ~(uint)(TraceAll | TraceFlow);
        uint stack = ReadStackPointer(system) - 32;
        uint vector = _isAddressError ? AddressErrorVector : BusErrorVector;
        Charge(0, 0, 36 - (11 * BusClocks));
        WriteFrame(stack, status, _pc, vector, format: 10);
        WriteFrameLong(stack + SpecialStatusOffset, _specialStatus & ~DataFaulted);
        WriteFrameLong(stack + PipeOffset, 0);
        WriteFrameLong(stack + FaultAddressOffset, _faultAddress);
        WriteFrameLong(stack + NextInstructionOffset, 0);
        WriteFrameLong(stack + OutputBufferOffset, 0);
        WriteFrameLong(stack + 0x1C, 0);
        EnterFaultHandler(vector, system, stack);
    }

    private void TakeLongFault(int steps, int progress, bool isPartial)
    {
        uint status = StatusRegister;
        uint system = (_system | Supervisor) & ~(uint)(TraceAll | TraceFlow);
        uint stack = ReadStackPointer(system) - (FaultFrameWords * 2);
        Charge(0, 0, 62 - (25 * BusClocks));
        WriteFrame(stack, status, _instruction, BusErrorVector, format: 11);
        uint state = (uint)steps | ((uint)progress << 8) | (isPartial ? 1u << 15 : 0);
        for (uint offset = 8; offset < FaultFrameWords * 2; offset += 4)
        {
            uint value = offset switch
            {
                SpecialStatusOffset => (state << 16) | _specialStatus,
                PipeOffset => 0,
                FaultAddressOffset => _faultAddress,
                NextInstructionOffset => _pc,
                OutputBufferOffset => _faultData,

                // Stage C has the word at the program counter, and stage B the next one.
                StageBAddressOffset => _pc + 2,
                VersionOffset => FrameVersion << 12,
                PartialOffset => _partial,
                InputBufferOffset => 0,
                _ => KeptStep(offset) is int step and >= 0 ? _log[step] : 0
            };

            WriteFrameLong(stack + offset, value);
        }

        EnterFaultHandler(BusErrorVector, system, stack);
    }

    // The step whose value an internal register of the long frame has, or -1.
    private static int KeptStep(uint offset) => offset switch
    {
        0x1C => 0,
        0x20 => 1,
        0x28 => 2,
        0x30 => 3,
        0x38 => 4,
        0x3C => 5,
        0x40 => 6,
        0x44 => 7,
        _ => -1
    };

    private void EnterFaultHandler(uint vector, uint system, uint stack)
    {
        uint handler = ReadVector(vector);
        SetSystem(system);
        _registers[A7] = stack;
        Jump(handler);
    }

    private void ReturnFromException()
    {
        if (!IsPrivileged()) { return; }

        while (true)
        {
            uint stack = _registers[A7];
            uint format = ReadFrame(stack + 6, size: 2);
            uint status = ReadFrame(stack, size: 2);
            uint pc = ReadFrame(stack + 2, size: 4);
            _clocks += BusClocks;
            const int ReadClocks = 4 * BusClocks;
            switch (format >> 12)
            {
                case 0:
                case 2:
                    Charge(1, 0, 18 - ReadClocks);
                    _registers[A7] = stack + (format >> 12 == 0 ? 8u : 12u);
                    SetSystem(status);
                    ConditionCodes = status;
                    Jump(pc);
                    return;
                case 1:
                    // The frame under it, on the stack that its status register has, is the one to return by. A fault
                    // there leaves this one done.
                    Charge(1, 0, 12 - ReadClocks);
                    _registers[A7] = stack + 8;
                    SetSystem(status);
                    ConditionCodes = status;
                    _startSystem = _system;
                    _step = 0;
                    _replay = 0;
                    continue;
                case 10:
                    ReturnFromShortFault(stack, status, pc);
                    return;
                case 11 when ReadFrame(stack + VersionOffset + 2, size: 2) >> 12 == FrameVersion:
                    ReturnFromLongFault(stack, status, pc);
                    return;
                default:
                    // The handler gets RTE's own address, with the frame it couldn't use above its own.
                    Charge(0, 0, 18 - FrameClocks(4));
                    TakeException(FormatErrorVector, _instruction, format: 0);
                    return;
            }
        }
    }

    private uint ReadFrame(uint address, int size)
    {
        _clocks += BusClocks;
        return Read(address, size, SupervisorData, locked: false);
    }

    private void ReturnFromShortFault(uint stack, uint status, uint pc)
    {
        uint specialStatus = ReadFrame(stack + SpecialStatusOffset, size: 4) & 0xFFFF;
        uint address = ReadFrame(stack + FaultAddressOffset, size: 4);
        uint data = ReadFrame(stack + OutputBufferOffset, size: 4);
        Charge(1, 0, 36 - (7 * BusClocks));
        _registers[A7] = stack + 32;
        SetSystem(status);
        ConditionCodes = status;
        if ((specialStatus & (DataFaulted | ReadCycle)) == DataFaulted)
        {
            // A write still to be done. This processor makes no such frame, but a handler can.
            Write(address, data, SizeOf(specialStatus), (int)specialStatus & 7, locked: false);
        }

        Jump(pc);
    }

    private static int SizeOf(uint specialStatus) => ((int)(specialStatus >> 4) - 1 & 3) + 1;

    // Goes on with the instruction that the frame is of. Its operand cycles up to the one that failed aren't run again;
    // that one is, unless the handler has done it and cleared its bit (8.2.2).
    private void ReturnFromLongFault(uint stack, uint status, uint pc)
    {
        uint state = ReadFrame(stack + SpecialStatusOffset, size: 4);
        uint specialStatus = state & 0xFFFF;
        uint pipe = ReadFrame(stack + PipeOffset, size: 4);
        uint next = ReadFrame(stack + NextInstructionOffset, size: 4);
        uint stageB = ReadFrame(stack + StageBAddressOffset, size: 4);
        uint input = ReadFrame(stack + InputBufferOffset, size: 4);
        uint partial = ReadFrame(stack + PartialOffset, size: 4);
        Span<uint> kept = stackalloc uint[KeptSteps];
        for (uint offset = 0x1C; offset <= 0x44; offset += 4)
        {
            int step = KeptStep(offset);
            if (step >= 0) { kept[step] = ReadFrame(stack + offset, size: 4); }
        }

        // The reads of the frame were steps too, so the log changes only after the last of them.
        kept.CopyTo(_log);

        Charge(1, 0, 76 - (19 * BusClocks));
        _registers[A7] = stack + (FaultFrameWords * 2);
        SetSystem(status);
        ConditionCodes = status;
        int steps = (int)(state >> 16) & 0xFF;
        bool isLocked = (specialStatus & ReadModifyWrite) != 0;
        bool isDone = (specialStatus & DataFaulted) == 0;
        bool isData = (specialStatus & (ReadModifyWrite | ReadCycle | 0x37)) != 0;
        if (isLocked && isDone)
        {
            // The handler has done the whole instruction.
            Jump(next);
            return;
        }

        if (isLocked)
        {
            steps = 0;
        }
        else if (isData && isDone)
        {
            int size = SizeOf(specialStatus);
            if ((specialStatus & ReadCycle) != 0 && steps < KeptSteps)
            {
                input &= SizeMask(size);
                _log[steps] = (state & 0x8000_0000) != 0 ? (partial << (size * 8)) | input : input;
            }

            steps++;
        }
        else if (!isData && (specialStatus & RerunStageC) == 0)
        {
            // The handler has read the instruction words.
            _hasPatch = true;
            _patchAddress = stageB - 2 & ~3u;
            _patch = (stageB & 2) != 0 ? pipe : pipe >> 16;
        }

        _resume = true;
        _resumeReplay = steps;
        _resumeProgress = (int)(state >> 24) & 0x1F;
        Jump(pc);
    }
}
