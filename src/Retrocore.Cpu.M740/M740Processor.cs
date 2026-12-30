// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  The processor of Mitsubishi's MELPS 740 microcontrollers: a 6502 with its stack in the zero page, instructions on
///  single bits, and a flag, T, that has its arithmetic work on memory in the accumulator's place.
/// </summary>
/// <remarks>
///  <para>
///   The instructions, their flags and each cycle's bus access follow the <em>MELPS 740 (Software) User's Manual</em>
///   (Mitsubishi, 1989), chapter 3 and Appendices 1 to 3. Cycles whose read strobe the manual shows idle make no
///   access here. Undefined opcodes throw.
///  </para>
///  <para>
///   Where the manual is silent: an interrupt is looked for at the start of each instruction, and its response runs as
///   <c>BRK</c>'s seven cycles do, with the first two idle; the N, V and Z flags of decimal arithmetic, which the
///   manual says to ignore, are those of the binary sum; an indirect <c>JMP</c>'s pointer in a page's last byte, which
///   it says not to use, wraps in the page as the 6502's does.
///  </para>
/// </remarks>
/// <typeparam name="TBus">The chip the processor is in.</typeparam>
public sealed partial class M740Processor<TBus> where TBus : IM740Bus
{
    /// <summary>
    ///  The carry flag.
    /// </summary>
    public const byte Carry = 0x01;

    /// <summary>
    ///  The zero flag.
    /// </summary>
    public const byte Zero = 0x02;

    /// <summary>
    ///  The interrupt disable flag.
    /// </summary>
    public const byte InterruptDisable = 0x04;

    /// <summary>
    ///  The decimal flag.
    /// </summary>
    public const byte Decimal = 0x08;

    /// <summary>
    ///  The break flag, set by <c>BRK</c> and cleared by an interrupt.
    /// </summary>
    public const byte BreakFlag = 0x10;

    /// <summary>
    ///  The T flag: arithmetic works on the zero page byte that X points at, in the accumulator's place.
    /// </summary>
    public const byte MemoryMode = 0x20;

    /// <summary>
    ///  The overflow flag.
    /// </summary>
    public const byte Overflow = 0x40;

    /// <summary>
    ///  The negative flag.
    /// </summary>
    public const byte Negative = 0x80;

    private const ushort ResetVector = 0xFFFE;
    private const ushort BreakVector = 0xFFF4;
    private const ushort SpecialPage = 0xFF00;
    private const int ResponseCycles = 7;

    private readonly ushort _addressMask;
    private TBus _bus;
    private M740Sequence _sequence = M740Sequence.Reset;
    private int _cycle;
    private byte _opcode;
    private M740Mode _mode;
    private M740Operation _operation;

    // The cycle that formed the effective address, or 0 until it has; the data's cycles count from it.
    private int _addressed;
    private ushort _address;
    private ushort _vector;
    private byte _data;
    private bool _toMemory;

    /// <summary>
    ///  Creates the processor in reset, with its registers clear but for the interrupt disable flag.
    /// </summary>
    /// <param name="bus">The chip. A struct is stored by value.</param>
    /// <param name="addressMask">The address bits the chip has, such as <c>$1FFF</c> for the M50740's 13.</param>
    public M740Processor(TBus bus, ushort addressMask = 0xFFFF)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
        _addressMask = addressMask;
    }

    /// <summary>
    ///  Gets the chip.
    /// </summary>
    public ref TBus Bus => ref _bus;

    /// <summary>
    ///  Gets or sets the accumulator.
    /// </summary>
    public byte A { get; set; }

    /// <summary>
    ///  Gets or sets index register X.
    /// </summary>
    public byte X { get; set; }

    /// <summary>
    ///  Gets or sets index register Y.
    /// </summary>
    public byte Y { get; set; }

    /// <summary>
    ///  Gets or sets the stack pointer, which points into the zero page.
    /// </summary>
    public byte S { get; set; }

    /// <summary>
    ///  Gets or sets the processor status register: N, V, T, B, D, I, Z and C from bit 7 down.
    /// </summary>
    public byte Status { get; set; } = InterruptDisable;

    /// <summary>
    ///  Gets the program counter: the address of the next byte to fetch.
    /// </summary>
    public ushort ProgramCounter { get; private set; }

    /// <summary>
    ///  Gets the cycles of the internal clock run since power-up.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets whether the next cycle starts an instruction or an interrupt's response.
    /// </summary>
    public bool IsInstructionBoundary => _sequence == M740Sequence.Boundary;

    /// <summary>
    ///  Gets whether the interrupt disable flag keeps interrupts waiting.
    /// </summary>
    public bool InterruptsDisabled => Has(InterruptDisable);

    /// <summary>
    ///  Gets whether <c>STP</c> has stopped the clock.
    /// </summary>
    public bool IsStopped => _sequence == M740Sequence.Stopped;

    /// <summary>
    ///  Starts a reset, abandoning the instruction in progress. Only the interrupt disable flag has a known value after
    ///  it; the other registers keep theirs, but for the stack pointer, which the sequence lowers by three.
    /// </summary>
    public void Reset()
    {
        _sequence = M740Sequence.Reset;
        _cycle = 0;
        Status |= InterruptDisable;
    }

    /// <summary>
    ///  Moves the program counter, at an instruction boundary or in reset, whose sequence it abandons.
    /// </summary>
    /// <param name="address">The next instruction's address.</param>
    /// <exception cref="InvalidOperationException">An instruction is in progress.</exception>
    public void JumpTo(ushort address)
    {
        if (_sequence is not (M740Sequence.Boundary or M740Sequence.Reset))
        {
            throw new InvalidOperationException("The program counter can only be moved at an instruction boundary.");
        }

        _sequence = M740Sequence.Boundary;
        ProgramCounter = (ushort)(address & _addressMask);
    }

    /// <summary>
    ///  Lets the processor run again after <c>STP</c>, once the chip's clock has settled.
    /// </summary>
    public void Resume()
    {
        if (_sequence == M740Sequence.Stopped) { _sequence = M740Sequence.Boundary; }
    }

    /// <summary>
    ///  Takes another processor's state.
    /// </summary>
    /// <param name="other">The other, whose bus is its own.</param>
    public void CopyFrom(M740Processor<TBus> other)
    {
        ArgumentNullException.ThrowIfNull(other);
        A = other.A;
        X = other.X;
        Y = other.Y;
        S = other.S;
        Status = other.Status;
        ProgramCounter = other.ProgramCounter;
        Cycles = other.Cycles;
        _sequence = other._sequence;
        _cycle = other._cycle;
        _opcode = other._opcode;
        _mode = other._mode;
        _operation = other._operation;
        _addressed = other._addressed;
        _address = other._address;
        _vector = other._vector;
        _data = other._data;
        _toMemory = other._toMemory;
    }

    /// <summary>
    ///  Runs one cycle of the internal clock. Does nothing while the clock is stopped.
    /// </summary>
    /// <exception cref="InvalidOperationException">The opcode fetched is undefined.</exception>
    public void Step()
    {
        if (_sequence == M740Sequence.Stopped) { return; }

        Cycles++;
        _cycle++;
        switch (_sequence)
        {
            case M740Sequence.Boundary:
                _cycle = 1;
                if (_bus.InterruptPending && !InterruptsDisabled)
                {
                    _sequence = M740Sequence.Interrupt;
                    break;
                }

                _sequence = M740Sequence.Instruction;
                _opcode = Fetch();
                (_mode, _operation) = M740Opcodes.All[_opcode];
                _addressed = 0;
                _toMemory = false;
                break;
            case M740Sequence.Instruction:
                RunInstruction();
                break;
            case M740Sequence.Interrupt:
                Respond(isBreak: false);
                break;
            case M740Sequence.Reset:
                RunReset();
                break;
        }
    }

    private void End() => _sequence = M740Sequence.Boundary;

    // The M50740 data sheet's Fig. 6 (data book, page 3-10): the stack pointer steps down as in an interrupt's
    // response, and then the reset's own vector is read. It shows the program counter and flags on the data bus, but
    // not whether they are written; here they aren't.
    private void RunReset()
    {
        if (_cycle is >= 3 and <= 5)
        {
            S--;
        }
        else if (_cycle == ResponseCycles - 1)
        {
            _data = Read(ResetVector);
        }
        else if (_cycle == ResponseCycles)
        {
            ProgramCounter = Word(_data, Read(ResetVector + 1));
            End();
        }
    }

    // Cycles 3 to 7 of BRK and of an interrupt's response.
    private void Respond(bool isBreak)
    {
        switch (_cycle)
        {
            case 3:
                Push((byte)(ProgramCounter >> 8));
                break;
            case 4:
                Push((byte)ProgramCounter);
                break;
            case 5:
                Set(BreakFlag, isBreak);
                Push(Status);
                break;
            case 6:
                Status |= InterruptDisable;
                _vector = isBreak ? BreakVector : _bus.AcknowledgeInterrupt();
                _data = Read(_vector);
                break;
            case ResponseCycles:
                ProgramCounter = Word(_data, Read((ushort)(_vector + 1)));
                End();
                break;
        }
    }

    private bool Has(byte flag) => (Status & flag) != 0;

    private void Set(byte flag, bool value) => Status = (byte)(value ? Status | flag : Status & ~flag);

    private ushort Word(byte low, byte high) => (ushort)((low | (high << 8)) & _addressMask);

    private byte Read(ushort address) => _bus.Read((ushort)(address & _addressMask));

    private void Write(ushort address, byte value) => _bus.Write((ushort)(address & _addressMask), value);

    private byte Fetch()
    {
        byte value = Read(ProgramCounter);
        ProgramCounter = (ushort)((ProgramCounter + 1) & _addressMask);
        return value;
    }

    private void Push(byte value)
    {
        Write(S, value);
        S--;
    }

    private byte Pull()
    {
        S++;
        return Read(S);
    }
}
