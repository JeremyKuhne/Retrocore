// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Pic1650;

/// <summary>
///  General Instrument's PIC1654: an 8-bit microcontroller with 512 12-bit words of ROM, a file of 32 registers whose
///  first ones are its counter, program counter, status and ports, a four-bit and an eight-bit port, and a two-level
///  return stack.
/// </summary>
/// <remarks>
///  <para>
///   From General Instrument's <em>PIC Series Microcomputer Data Manual</em> (1983). <see cref="Step"/> runs one
///   instruction, in one machine cycle, or two if it changes the program counter: a <c>GOTO</c>, <c>CALL</c> or
///   <c>RETLW</c>, a skip that is taken, or a write to F2.
///  </para>
///  <para>
///   An instruction that changes a port reads its pins first and writes the whole port back, as the manual warns, so
///   an input pin held low is latched low by a change of another bit.
///  </para>
///  <para>
///   Where the manual says nothing: the status register's unused upper bits read as ones, as it says of the file
///   select register's; an instruction that puts its result in the status register and sets status bits leaves the
///   bits it sets; and the undefined instruction words $001-$01F do nothing.
///  </para>
/// </remarks>
/// <typeparam name="TPins">What the pins connect to.</typeparam>
public sealed class Pic1654Processor<TPins> where TPins : IPic1654Pins
{
    /// <summary>
    ///  The ROM's size, in 12-bit words.
    /// </summary>
    public const int RomSize = 0x200;

    /// <summary>
    ///  How many registers the file has.
    /// </summary>
    public const int FileSize = 0x20;

    private const int AddressMask = RomSize - 1;
    private const int Indirect = 0;
    private const int Counter = 1;
    private const int ProgramCounterFile = 2;
    private const int StatusFile = 3;
    private const int FileSelect = 4;
    private const int PortA = 5;
    private const int PortB = 6;
    private const byte CarryBit = 1;
    private const byte DigitCarryBit = 2;
    private const byte ZeroBit = 4;
    private const byte StatusOnes = 0xF0;
    private const byte FileSelectOnes = 0xE0;
    private const byte PortAMask = 0x0F;

    private readonly ushort[] _rom;
    private readonly byte[] _file = new byte[FileSize];
    private TPins _pins;
    private int _pc;
    private int _first;
    private int _second;
    private bool _jumped;

    /// <summary>
    ///  Creates the microcontroller, reset.
    /// </summary>
    /// <param name="rom">The 512 words, copied.</param>
    /// <param name="pins">What the pins connect to.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 512 words, or one is over 12 bits.</exception>
    public Pic1654Processor(ReadOnlySpan<ushort> rom, TPins pins)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException("The PIC1654's ROM is 512 words.", nameof(rom));
        }

        if (rom.ContainsAnyExceptInRange((ushort)0, (ushort)0xFFF))
        {
            throw new ArgumentException("A PIC1654's instruction is 12 bits.", nameof(rom));
        }

        _rom = rom.ToArray();
        _pins = pins;
        Reset();
    }

    /// <summary>
    ///  Gets the pins.
    /// </summary>
    public ref TPins Pins => ref _pins;

    /// <summary>
    ///  Gets the machine cycles run since power-up.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets the program counter, 9 bits.
    /// </summary>
    public int ProgramCounter => _pc;

    /// <summary>
    ///  Gets W, the working register.
    /// </summary>
    public byte W { get; private set; }

    /// <summary>
    ///  Gets the status register: the carry in bit 0, the digit carry in bit 1 and the zero bit in bit 2.
    /// </summary>
    public byte Status => (byte)(_file[StatusFile] | StatusOnes);

    /// <summary>
    ///  Gets the two-level return stack, the most recent first.
    /// </summary>
    public (int First, int Second) Stack => (_first, _second);

    /// <summary>
    ///  Gets the register file as it is stored: the ports' latches rather than their pins, and nothing in F0 and F2.
    /// </summary>
    public ReadOnlySpan<byte> File => _file;

    /// <summary>
    ///  Resets it, as MCLR does: the program counter to the last word of ROM and the ports' latches to ones. The other
    ///  registers keep their contents.
    /// </summary>
    public void Reset()
    {
        _pc = AddressMask;
        Write(PortA, 0xFF);
        Write(PortB, 0xFF);
    }

    /// <summary>
    ///  Counts a falling edge on the RTCC pin in F1.
    /// </summary>
    public void CountExternal() => _file[Counter]++;

    /// <summary>
    ///  Runs one instruction.
    /// </summary>
    /// <returns>The machine cycles it took, 1 or 2.</returns>
    public int Step()
    {
        int instruction = _rom[_pc];
        _pc = (_pc + 1) & AddressMask;
        _jumped = false;
        if (instruction < 0x400)
        {
            ExecuteFile(instruction);
        }
        else if (instruction < 0x800)
        {
            ExecuteBit(instruction);
        }
        else
        {
            ExecuteLiteral(instruction);
        }

        int cycles = _jumped ? 2 : 1;
        Cycles += (ulong)cycles;
        return cycles;
    }

    private void ExecuteFile(int instruction)
    {
        int file = instruction & 0x1F;
        bool toFile = (instruction & 0x20) != 0;
        int operation = instruction >> 6;
        if (operation == 0)
        {
            // MOVWF, and NOP.
            if (toFile) { Write(file, W); }
            return;
        }

        if (operation == 1)
        {
            // CLRF and CLRW, neither of which reads the register.
            Store(file, toFile, 0);
            SetZero(0);
            return;
        }

        byte value = Read(file);
        bool carry = (_file[StatusFile] & CarryBit) != 0;
        byte result = operation switch
        {
            2 => (byte)(value - W),
            3 or 11 => (byte)(value - 1),
            4 => (byte)(W | value),
            5 => (byte)(W & value),
            6 => (byte)(W ^ value),
            7 => (byte)(W + value),
            8 => value,
            9 => (byte)~value,
            10 or 15 => (byte)(value + 1),
            12 => (byte)((value >> 1) | (carry ? 0x80 : 0)),
            13 => (byte)((value << 1) | (carry ? 1 : 0)),
            _ => (byte)((value >> 4) | (value << 4)),
        };

        byte w = W;
        Store(file, toFile, result);
        switch (operation)
        {
            case 2:
                SetStatus(CarryBit, value >= w);
                SetStatus(DigitCarryBit, (value & 0xF) >= (w & 0xF));
                SetZero(result);
                break;
            case 7:
                SetStatus(CarryBit, value + w > 0xFF);
                SetStatus(DigitCarryBit, (value & 0xF) + (w & 0xF) > 0xF);
                SetZero(result);
                break;
            case 11 or 15:
                SkipIf(result == 0);
                break;
            case 12:
                SetStatus(CarryBit, (value & 1) != 0);
                break;
            case 13:
                SetStatus(CarryBit, (value & 0x80) != 0);
                break;
            case 14:
                break;
            default:
                SetZero(result);
                break;
        }
    }

    private void ExecuteBit(int instruction)
    {
        int file = instruction & 0x1F;
        int bit = 1 << ((instruction >> 5) & 7);
        byte value = Read(file);
        switch (instruction >> 8)
        {
            case 4:
                Write(file, (byte)(value & ~bit));
                break;
            case 5:
                Write(file, (byte)(value | bit));
                break;
            case 6:
                SkipIf((value & bit) == 0);
                break;
            default:
                SkipIf((value & bit) != 0);
                break;
        }
    }

    private void ExecuteLiteral(int instruction)
    {
        byte literal = (byte)instruction;
        switch (instruction >> 8)
        {
            case 8:
                W = literal;
                Jump(_first);
                _first = _second;
                break;
            case 9:
                _second = _first;
                _first = _pc;
                Jump(literal);
                break;
            case 10 or 11:
                Jump(instruction & AddressMask);
                break;
            case 12:
                W = literal;
                break;
            case 13:
                W |= literal;
                SetZero(W);
                break;
            case 14:
                W &= literal;
                SetZero(W);
                break;
            default:
                W ^= literal;
                SetZero(W);
                break;
        }
    }

    private void Jump(int address)
    {
        _pc = address;
        _jumped = true;
    }

    private void SkipIf(bool condition)
    {
        if (condition) { Jump((_pc + 1) & AddressMask); }
    }

    private void Store(int file, bool toFile, byte value)
    {
        if (toFile) { Write(file, value); } else { W = value; }
    }

    private void SetZero(byte value) => SetStatus(ZeroBit, value == 0);

    private void SetStatus(byte bit, bool set)
    {
        ref byte status = ref _file[StatusFile];
        status = (byte)(set ? status | bit : status & ~bit);
    }

    private int Select(int file) => file == Indirect ? _file[FileSelect] & (FileSize - 1) : file;

    private byte Read(int file)
    {
        file = Select(file);
        return file switch
        {
            // F0 through itself is no register.
            Indirect => 0,
            ProgramCounterFile => (byte)_pc,
            StatusFile => Status,
            FileSelect => (byte)(_file[FileSelect] | FileSelectOnes),
            PortA => (byte)(_file[PortA] & _pins.ReadA() & PortAMask),
            PortB => (byte)(_file[PortB] & _pins.ReadB()),
            _ => _file[file],
        };
    }

    private void Write(int file, byte value)
    {
        file = Select(file);
        switch (file)
        {
            case Indirect:
                break;
            case ProgramCounterFile:
                // The ninth bit is always a 0.
                Jump(value);
                break;
            case PortA:
                _file[PortA] = (byte)(value & PortAMask);
                _pins.WriteA(_file[PortA]);
                break;
            case PortB:
                _file[PortB] = value;
                _pins.WriteB(value);
                break;
            default:
                _file[file] = value;
                break;
        }
    }
}
