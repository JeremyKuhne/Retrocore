// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

/// <summary>
///  Intel's 8098: the MCS-96 microcontroller with an eight-bit bus, 232 bytes of registers, two timers, a serial port,
///  an analog converter and the high-speed output unit's timers.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="Step"/> runs one instruction, or the call of an interrupt. Time is counted in <see cref="States"/>, each
///   three periods of the crystal.
///  </para>
///  <para>
///   Sources: Intel's <i>8X9X User's Manual</i> (272457-001, December 1993) for the registers, the interrupts, the
///   peripherals and the opcodes with their times, and the instruction set chapter of its <i>Embedded Controller
///   Handbook</i>, volume II (1988), for what each instruction does. Their times are for a 16-bit bus with a full
///   queue. What the eight-bit bus adds is from the manual's "Bus width": a state for a word read, two for a word
///   written and up to one for each byte of an instruction that the queue of four doesn't have. How full the queue is
///   isn't documented: a byte is taken to need two states in which the bus isn't used for data.
///  </para>
///  <para>
///   Where the manuals leave a flag undefined it keeps its value, but for N after a shift and V after a
///   signed division, which follow the result.
///   The serial port always runs as in its mode 1, ten bits to a byte. The high-speed input unit, and what the high-speed output unit does to its pins, aren't here.
///  </para>
/// </remarks>
/// <typeparam name="TBus">What the processor is connected to.</typeparam>
public sealed partial class Intel8098<TBus> where TBus : IIntel8098Bus
{
    /// <summary>
    ///  Where the program starts after a reset.
    /// </summary>
    public const ushort ResetAddress = 0x2080;

    private const int StackPointerRegister = 0x18;
    private const int QueueLength = 8;

    private readonly byte[] _registers = new byte[256];
    private TBus _bus;
    private ushort _pc;
    private Mcs96Status _status;
    private bool _holdsInterrupts;
    private bool _hasJumped;

    // The bytes of the program that the bus has fetched ahead, in halves.
    private int _queue;
    private int _states;
    private int _dataStates;
    private int _length;

    /// <summary>
    ///  Creates the processor, reset.
    /// </summary>
    /// <param name="bus">What it is connected to.</param>
    public Intel8098(TBus bus)
    {
        _bus = bus;
        Reset();
    }

    /// <summary>
    ///  Gets what the processor is connected to.
    /// </summary>
    public ref TBus Bus => ref _bus;

    /// <summary>
    ///  Gets the states run since it was made.
    /// </summary>
    public ulong States { get; private set; }

    /// <summary>
    ///  Gets the address of the next instruction.
    /// </summary>
    public ushort ProgramCounter => _pc;

    /// <summary>
    ///  Gets the program status word with the interrupt mask in its low byte.
    /// </summary>
    public ushort StatusWord => (ushort)((ushort)_status | (byte)Mask);

    /// <summary>
    ///  Gets the register file. The peripherals' registers, below <c>18h</c>, aren't in it.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Resets the processor, as a low level at its RESET pin does.
    /// </summary>
    public void Reset()
    {
        _pc = ResetAddress;
        _status = Mcs96Status.None;
        _holdsInterrupts = false;
        _queue = 0;
        _hasJumped = true;
        ResetPeripherals();
    }

    /// <summary>
    ///  Runs an instruction or the call of an interrupt.
    /// </summary>
    /// <returns>The states that it took.</returns>
    public int Step()
    {
        _states = 0;
        _dataStates = 0;
        _length = 0;
        _hasJumped = false;
        bool held = _holdsInterrupts;
        _holdsInterrupts = false;
        if (!held && (_status & Mcs96Status.Interrupts) != 0 && (Pending & Mask) != 0)
        {
            CallInterrupt();
        }
        else
        {
            Execute(FetchByte());
            FillQueue();
        }

        States += (uint)_states;
        if (States >= _nextEvent) { RunEvents(); }
        return _states;
    }

    private void CallInterrupt()
    {
        int number = BitOperations.Log2((uint)(Pending & Mask));
        Pending &= (Mcs96Interrupts)~(1 << number);
        CallVector(number);
    }

    private void CallVector(int number)
    {
        _states += 21;
        Call();
        Jump(ReadWord((ushort)(0x2000 + (number * 2))));

        // The manual's count has the vector's word in it, but for the state that the narrow bus adds.
        _states -= 5;
        _holdsInterrupts = true;
    }

    // Starts again at an address, for which the queue is emptied. The jumps' times include filling it with a byte.
    private void Jump(ushort address)
    {
        _pc = address;
        _queue = 2;
        _hasJumped = true;
    }

    private void FillQueue()
    {
        if (_hasJumped) { return; }
        _queue += Math.Max(0, _states - _dataStates) - (_length * 2);
        if (_queue < 0)
        {
            _states += (1 - _queue) / 2;
            _queue = 0;
        }
        else if (_queue > QueueLength)
        {
            _queue = QueueLength;
        }
    }

    private byte FetchByte()
    {
        _length++;
        return _bus.Read(_pc++);
    }

    private ushort FetchWord()
    {
        int low = FetchByte();
        return (ushort)(low | (FetchByte() << 8));
    }

    private byte ReadByte(ushort address)
    {
        if (address < 0x100) { return ReadRegister(address); }
        _states += 5;
        _dataStates += 2;
        return _bus.Read(address);
    }

    private ushort ReadWord(ushort address)
    {
        if (address < 0x100) { return ReadRegisterWord(address); }
        _states += 6;
        _dataStates += 4;

        // Intel doesn't define a word at an odd address. On this eight-bit bus it is two reads of a byte, and the MT-32's
        // firmware reads its reverb level this way, so the low byte has to be the one addressed.
        int low = _bus.Read(address);
        return (ushort)(low | (_bus.Read((ushort)(address + 1)) << 8));
    }

    private void WriteByte(ushort address, byte value)
    {
        if (address < 0x100)
        {
            WriteRegister(address, value);
            return;
        }

        _states += 4;
        _dataStates += 2;
        _bus.Write(address, value);
    }

    private void WriteWord(ushort address, ushort value)
    {
        if (address < 0x100)
        {
            WriteRegisterWord(address, value);
            return;
        }

        _states += 6;
        _dataStates += 4;
        _bus.Write(address, (byte)value);
        _bus.Write((ushort)(address + 1), (byte)(value >> 8));
    }

    private byte ReadRegister(int register) =>
        register < StackPointerRegister ? ReadPeripheral(register) : _registers[register];

    private void WriteRegister(int register, byte value)
    {
        if (register < StackPointerRegister) { WritePeripheral(register, value); }
        else { _registers[register] = value; }
    }

    private ushort ReadRegisterWord(int register)
    {
        register &= 0xFE;
        return register < StackPointerRegister
            ? ReadPeripheralWord(register)
            : (ushort)(_registers[register] | (_registers[register + 1] << 8));
    }

    private void WriteRegisterWord(int register, ushort value)
    {
        register &= 0xFE;
        if (register < StackPointerRegister)
        {
            WritePeripheralWord(register, value);
            return;
        }

        _registers[register] = (byte)value;
        _registers[register + 1] = (byte)(value >> 8);
    }

    private uint ReadRegisterLong(int register) =>
        ReadRegisterWord(register & 0xFC) | ((uint)ReadRegisterWord((register & 0xFC) + 2) << 16);

    private void WriteRegisterLong(int register, uint value)
    {
        WriteRegisterWord(register & 0xFC, (ushort)value);
        WriteRegisterWord((register & 0xFC) + 2, (ushort)(value >> 16));
    }

    private void Push(ushort value)
    {
        ushort stack = (ushort)(ReadRegisterWord(StackPointerRegister) - 2);
        WriteRegisterWord(StackPointerRegister, stack);
        WriteWord(stack, value);
    }

    private ushort Pop()
    {
        ushort stack = ReadRegisterWord(StackPointerRegister);
        WriteRegisterWord(StackPointerRegister, (ushort)(stack + 2));
        return ReadWord(stack);
    }
}
