// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68030.M68030StatusBits;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // Table 8-1's vectors.
    private const uint BusErrorVector = 2;
    private const uint AddressErrorVector = 3;
    private const uint IllegalVector = 4;
    private const uint ZeroDivideVector = 5;
    private const uint CheckVector = 6;
    private const uint TrapOnConditionVector = 7;
    private const uint PrivilegeVector = 8;
    private const uint TraceVector = 9;
    private const uint LineAVector = 10;
    private const uint LineFVector = 11;
    private const uint FormatErrorVector = 14;
    private const uint AutovectorBase = 24;
    private const uint TrapVector = 32;
    private const uint TranslationErrorVector = 56;

    private const int SupervisorData = 5;
    private const int SupervisorProgram = 6;
    private const int CpuSpace = 7;

    private int _interruptLevel;
    private bool _nonMaskablePending;

    // The instruction that runs, and the upper byte of the status register when it started.
    private uint _instruction;
    private uint _startSystem;
    private bool _flowChanged;
    private bool _isTraced;

    /// <summary>
    ///  Gets or sets the interrupt level on the processor's pins, 0 for none. The next step looks at it. A rise to
    ///  level 7 interrupts whatever the mask is.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The value is outside 0 to 7.</exception>
    public int InterruptLevel
    {
        get => _interruptLevel;
        set
        {
            ArgumentOutOfRangeException.ThrowIfNegative(value);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, 7);
            _nonMaskablePending = value == 7 && (_nonMaskablePending || _interruptLevel != 7);
            _interruptLevel = value;
        }
    }

    private bool InterruptDue() => _interruptLevel > (int)(_system >> 8 & 7) || _nonMaskablePending;

    // The clocks of the bus cycles in starting an exception: a cycle for each word of a four-word frame, the
    // instruction address of a six-word one as a long, and the vector.
    private static int FrameClocks(int words) => (words == 4 ? 5 : 6) * BusClocks;

    // Starts an exception: a frame of format 0 or 2 on the active supervisor stack, and the handler's address. The
    // registers change once nothing can fail.
    private void TakeException(uint vector, uint pc, uint format)
    {
        uint status = StatusRegister;
        uint system = (_system | Supervisor) & ~(uint)(TraceAll | TraceFlow);
        uint size = format == 2 ? 12u : 8u;
        uint stack = ReadStackPointer(system) - size;
        _pushed = size;
        WriteFrame(stack, status, pc, vector, format);
        uint handler = ReadVector(vector);
        _pushed = 0;
        SetSystem(system);
        _registers[A7] = stack;
        Jump(handler);
    }

    private void WriteFrame(uint stack, uint status, uint pc, uint vector, uint format)
    {
        WriteFrameWord(stack, status);
        WriteFrameLong(stack + 2, pc);

        // Its second cycle: a stack pointer that is a multiple of four puts the program counter in two longwords.
        _clocks += BusClocks;
        WriteFrameWord(stack + 6, (format << 12) | (vector << 2));
        if (format == 2) { WriteFrameLong(stack + 8, _instruction); }
    }

    private void WriteFrameWord(uint address, uint value)
    {
        _clocks += BusClocks;
        Write(address, value, size: 2, SupervisorData, locked: false);
    }

    private void WriteFrameLong(uint address, uint value)
    {
        _clocks += BusClocks;
        Write(address, value, size: 4, SupervisorData, locked: false);
    }

    private uint ReadVector(uint vector)
    {
        _clocks += BusClocks;
        return Read(_vectorBase + (vector << 2), size: 4, SupervisorData, locked: false);
    }

    // An opcode that the 68030 doesn't run. The handler gets the instruction's own address.
    private void TakeUnimplemented(uint vector)
    {
        _isTraced = false;
        Charge(0, 0, 18 - FrameClocks(4));
        TakeException(vector, _instruction, format: 0);
    }

    // Takes the privilege violation exception in user mode.
    private bool IsPrivileged()
    {
        if (IsSupervisor) { return true; }

        TakeUnimplemented(PrivilegeVector);
        return false;
    }

    // The trace exception, which comes after the instruction and any exception that it makes (8.1.12).
    private void Trace(uint system)
    {
        if (!_isTraced || ((system & TraceAll) == 0 && !_flowChanged)) { return; }

        TakeTrace();
    }

    private void TakeTrace()
    {
        _atBoundary = true;
        _inTrace = true;
        _step = 0;
        _replay = 0;
        Charge(0, 0, 22 - FrameClocks(6));
        TakeException(TraceVector, _pc, format: 2);
        _inTrace = false;
        _atBoundary = false;
    }

    private void TakeReset()
    {
        _resetPending = false;
        _faultInProgress = true;
        _atBoundary = true;
        SetSystem(Supervisor | InterruptMask);
        _vectorBase = 0;
        _cacheRegister = 0;
        UpdateCacheControl();
        _instructionCache.Clear();
        _dataCache.Clear();
        SetTranslationControl(_translationControl & ~EnableTranslation);
        SetTransparent(ref _transparent0, _transparent0 & ~EnableTransparent);
        SetTransparent(ref _transparent1, _transparent1 & ~EnableTransparent);
        _tail = 0;
        _step = 0;

        // The manual gives no time for what comes before the two reads.
        _clocks += BusClocks;
        uint stack = Read(0, size: 4, SupervisorProgram, locked: false);
        _clocks += BusClocks;
        uint start = Read(4, size: 4, SupervisorProgram, locked: false);
        _registers[A7] = stack;
        Jump(start);
        _faultInProgress = false;
        _atBoundary = false;
    }

    private void TakeInterrupt()
    {
        int level = _nonMaskablePending ? 7 : _interruptLevel;
        _instruction = _pc;
        _atBoundary = true;
        _step = 0;
        Charge(0, 0, 23 - FrameClocks(4) - BusClocks);
        _clocks += BusClocks;
        uint vector = AcknowledgeInterrupt(level);
        uint status = StatusRegister;
        uint system = (_system | Supervisor) & ~(uint)(TraceAll | TraceFlow | InterruptMask) | ((uint)level << 8);
        uint stack = ReadStackPointer(system) - 8;
        WriteFrame(stack, status, _pc, vector, format: 0);
        uint throwaway = 0;
        bool fromMaster = (system & Master) != 0;
        if (fromMaster)
        {
            // A second frame for the interrupt stack, which RTE throws away.
            throwaway = ReadStackPointer(Supervisor) - 8;
            _clocks += 33 - 23 - (4 * BusClocks);
            WriteFrame(throwaway, status | Supervisor, _pc, vector, format: 1);
        }

        uint handler = ReadVector(vector);
        SetSystem(system);
        _registers[A7] = stack;
        if (fromMaster)
        {
            SetSystem(system & ~(uint)Master);
            _registers[A7] = throwaway;
        }

        if (level == 7) { _nonMaskablePending = false; }
        Jump(handler);
        _atBoundary = false;
    }

    // Reads the vector number in CPU space at the level's address (7.4.1).
    private uint AcknowledgeInterrupt(int level)
    {
        long start = Math.Max(_clocks - BusClocks, _busFree);
        _clocks = start;
        uint address = 0xFFFF_FFF1 | ((uint)level << 1);
        M68030BusAccess access = M68030BusAccess.CreateUnchecked(CpuSpace, size: 1);
        M68030BusResponse response = _bus.Read(address, access, out uint value);
        _clocks += BusClocks + response.WaitClocks;
        _busFree = _clocks;
        return response.Ending switch
        {
            BusEnding.Peripheral => AutovectorBase + (uint)level,
            BusEnding.BusError => AutovectorBase,
            _ => LowestByte(value, response.Port)
        };
    }

    // The byte on a port's least significant data lines, where a device puts its vector (7.4.1).
    private static uint LowestByte(uint value, M68030PortSize port) => port switch
    {
        M68030PortSize.Long => value & 0xFF,
        M68030PortSize.Word => (value >> 16) & 0xFF,
        _ => value >> 24
    };

    private void Stop()
    {
        if (!IsPrivileged()) { return; }

        uint value = FetchWord();
        Charge(0, 0, 8);
        bool isTraced = (_system & (TraceAll | TraceFlow)) != 0;
        SetStatus(value);

        // A traced STOP loads the status register and doesn't stop (8.1.7).
        _stopped = !isTraced;
    }

    // Changes the whole status register. The pipe starts again, as the words in it came from the old mode.
    private void SetStatus(uint value)
    {
        SetSystem(value);
        ConditionCodes = value;
        Jump(_pc);
    }

    private void ImmediateToStatus(uint opcode)
    {
        bool whole = (opcode & 0x40) != 0;
        if (whole && !IsPrivileged()) { return; }

        uint value = FetchWord();
        Charge(4, 0, 12);
        uint status = StatusRegister;
        value = Upper(opcode) switch
        {
            0 => status | value,
            1 => status & value,
            _ => status ^ value
        };

        if (whole)
        {
            SetStatus(value);
        }
        else
        {
            ConditionCodes = value;
            Jump(_pc);
        }
    }

    // MOVE from SR, and from CCR, which user programs may use.
    private void MoveFromStatus(uint opcode)
    {
        bool whole = (opcode & 0x200) == 0;
        if (whole && !IsPrivileged()) { return; }

        uint value = whole ? StatusRegister : ConditionCodes;
        if (IsRegister(opcode))
        {
            Charge(2, 0, 4);
            WriteData((int)opcode, value, size: 2);
            return;
        }

        uint address = CalculateAddress(opcode, size: 2, M68030AddressTiming.Calculate, operationHead: 2);
        Charge(2, 0, 4);
        Write(address, value, size: 2);
    }

    private void MoveToConditionCodes(uint opcode)
    {
        uint value = FetchOperand(opcode, size: 2);
        if (IsRegister(opcode)) { Charge(4, 0, 4); } else { Charge(0, 0, 4); }
        ConditionCodes = value;
    }

    private void MoveToStatus(uint opcode)
    {
        if (!IsPrivileged()) { return; }

        uint value = FetchOperand(opcode, size: 2);
        Charge(0, 0, 8);
        SetStatus(value);
    }

    private void MoveUserStack(uint opcode)
    {
        if (!IsPrivileged()) { return; }

        Charge(4, 0, 4);
        ref uint register = ref _registers[8 + ((int)opcode & 7)];
        if ((opcode & 8) != 0) { register = _userStack; } else { _userStack = register; }
    }

    private void MoveControl(uint opcode)
    {
        if (!IsPrivileged()) { return; }

        uint extension = FetchWord();
        uint control = extension & 0xFFF;
        if (control is not (<= 2 or (>= 0x800 and <= 0x804)))
        {
            TakeUnimplemented(IllegalVector);
            return;
        }

        ref uint register = ref _registers[(int)(extension >> 12)];
        if ((opcode & 1) == 0)
        {
            Charge(6, 0, 6);
            register = control switch
            {
                0 => _sourceFunctionCode,
                1 => _destinationFunctionCode,
                2 => _cacheRegister,
                0x800 => _userStack,
                0x801 => _vectorBase,
                0x802 => _cacheAddress,
                0x803 => ReadStackPointer(Supervisor | Master),
                _ => ReadStackPointer(Supervisor)
            };

            return;
        }

        uint value = register;
        if (control <= 2) { Charge(4, 0, 12); } else { Charge(6, 0, 6); }
        switch (control)
        {
            case 0:
                _sourceFunctionCode = value & 7;
                break;
            case 1:
                _destinationFunctionCode = value & 7;
                break;
            case 2:
                SetCacheControl(value);
                break;
            case 0x800:
                _userStack = value;
                break;
            case 0x801:
                _vectorBase = value;
                break;
            case 0x802:
                _cacheAddress = value;
                break;
            case 0x803:
                WriteStackPointer(Supervisor | Master, value);
                break;
            default:
                WriteStackPointer(Supervisor, value);
                break;
        }
    }

    // MOVES: an operand in the space that SFC or DFC names.
    private void MoveSpace(uint opcode)
    {
        if (!IsPrivileged()) { return; }

        uint extension = FetchWord();
        int size = OperandSize(opcode);
        int register = (int)(extension >> 12);
        bool writes = (extension & 0x800) != 0;
        uint address = CalculateAddress(
            opcode,
            size,
            M68030AddressTiming.CalculateWord,
            operationHead: writes ? 2 : 3);

        // A bus error's handler can change SFC and DFC, and the cycle stays in the space that it was in.
        int space = (int)Remember(writes ? _destinationFunctionCode : _sourceFunctionCode);
        if (writes)
        {
            Charge(2, 1, 5);
            Write(address, _registers[register], size, space, locked: false);
            return;
        }

        Charge(3, 0, 7);
        uint value = Read(address, size, space, locked: false);
        if (register >= 8)
        {
            _registers[register] = SignExtend(value, size);
        }
        else
        {
            WriteData(register, value, size);
        }
    }

    // BKPT reads in CPU space for a debugger's hardware to answer with an instruction. Nothing there means an illegal
    // instruction (7.4.2).
    private void Breakpoint(uint opcode)
    {
        Charge(1, 0, 9);
        _clocks = Math.Max(_clocks, _busFree + BusClocks) - BusClocks;
        uint address = (opcode & 7) << 2;
        M68030BusAccess access = M68030BusAccess.CreateUnchecked(CpuSpace, size: 2);
        M68030BusResponse response = _bus.Read(address, access, out uint value);
        _clocks += BusClocks + response.WaitClocks;
        uint replacement = value >> 16;
        if (response.Ending != BusEnding.BusError && response.Port == M68030PortSize.Byte)
        {
            // An 8-bit device takes two cycles.
            access = M68030BusAccess.CreateUnchecked(CpuSpace, size: 1);
            response = _bus.Read(address + 1, access, out uint low);
            _clocks += BusClocks + response.WaitClocks;
            replacement = (replacement & 0xFF00) | (low >> 24);
        }

        _busFree = _clocks;
        if (response.Ending == BusEnding.BusError)
        {
            TakeUnimplemented(IllegalVector);
            return;
        }

        if (M68030Decoder.Operations[replacement] == M68030Operation.Breakpoint)
        {
            TakeUnimplemented(IllegalVector);
            return;
        }

        Execute(replacement);
    }
}
