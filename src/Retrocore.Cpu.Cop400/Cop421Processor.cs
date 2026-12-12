// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Cop400;

/// <summary>
///  National Semiconductor's COP421: a 4-bit microcontroller with 1K of ROM, 64 nibbles of RAM, an 8-bit L port, 4-bit
///  G and D ports, a serial shift register or counter on SI, SO and SK, and an 8-bit timer.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="Step"/> runs one instruction cycle, which on the Lisa is 16 periods of its 3.93216 MHz crystal. A
///   one-byte instruction takes one cycle (but <c>LQID</c> and <c>JID</c> take two) and a two-byte one two; a skipped
///   instruction takes as many cycles as it has bytes. The COP421 is the COP420 without its IN port, so without the IN1
///   interrupt; <c>ININ</c> and <c>INIL</c> read 0.
///  </para>
///  <para>
///   The timer counts at the start of every fourth instruction cycle since power-up (<see cref="Cycles"/> a multiple of
///   four), the first included, so after power-up it first overflows at the start of the 1,021st cycle; <c>SKT</c>
///   skips once after it overflows. The serial register shifts SI in, and SIO's top bit out on SO if EN3 is set, every
///   cycle while EN0 is clear, with SK pulsing while the SK latch is set; while EN0 is set it counts down on each SI
///   pulse (high for two cycles, then low for two), SO is EN3, and SK is the SK latch.
///  </para>
///  <para>
///   Sources: MAME's <c>cop400.cpp</c> and <c>cop400op.hxx</c> (Curt Coder), which this core follows instruction for
///   instruction, including the page rule of <c>JP</c> and <c>JSRP</c> (decided by the page of the address after the
///   opcode) and the skipping of each <c>LBI</c> that follows another.
///  </para>
/// </remarks>
/// <typeparam name="TPins">What the pins connect to.</typeparam>
public sealed class Cop421Processor<TPins> where TPins : ICop421Pins
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int RomSize = 0x400;

    /// <summary>
    ///  The RAM's size, in 4-bit digits.
    /// </summary>
    public const int RamSize = 0x40;

    private const int AddressMask = RomSize - 1;
    private const int RamMask = RamSize - 1;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private TPins _pins;

    private int _pc;
    private int _sa;
    private int _sb;
    private int _sc;
    private byte _opcode;
    private bool _secondByte;
    private bool _skip;
    private int _skipLbi;
    private int _serialInput;

    /// <summary>
    ///  Creates the COP, reset.
    /// </summary>
    /// <param name="rom">The 1K ROM, copied.</param>
    /// <param name="pins">What the pins connect to.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 1K.</exception>
    public Cop421Processor(ReadOnlySpan<byte> rom, TPins pins)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException("The COP421's ROM is 1K.", nameof(rom));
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
    ///  Gets the RAM, one 4-bit digit a byte.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the instruction cycles run since power-up.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets the program counter, 10 bits.
    /// </summary>
    public int ProgramCounter => _pc;

    /// <summary>
    ///  Gets the accumulator, 4 bits.
    /// </summary>
    public byte A { get; private set; }

    /// <summary>
    ///  Gets the RAM address: Br in bits 4-5, Bd in bits 0-3.
    /// </summary>
    public byte B { get; private set; }

    /// <summary>
    ///  Gets the carry.
    /// </summary>
    public bool Carry { get; private set; }

    /// <summary>
    ///  Gets the 8-bit Q latch, which drives the L port while EN2 is set.
    /// </summary>
    public byte Q { get; private set; }

    /// <summary>
    ///  Gets the G port's latch.
    /// </summary>
    public byte G { get; private set; }

    /// <summary>
    ///  Gets the enable register, EN0-EN3.
    /// </summary>
    public byte Enable { get; private set; }

    /// <summary>
    ///  Gets the serial register SIO, 4 bits: a shift register while EN0 is clear, a counter while it is set.
    /// </summary>
    public byte SerialRegister { get; private set; }

    /// <summary>
    ///  Gets the SK latch, which <c>XAS</c> loads from the carry.
    /// </summary>
    public bool SkLatch { get; private set; }

    /// <summary>
    ///  Gets the 8-bit timer.
    /// </summary>
    public byte Timer { get; private set; }

    /// <summary>
    ///  Gets whether the timer has overflowed since <c>SKT</c> last skipped.
    /// </summary>
    public bool TimerOverflow { get; private set; }

    /// <summary>
    ///  Gets the three-level return stack, the most recent first.
    /// </summary>
    public (int First, int Second, int Third) Stack => (_sa, _sb, _sc);

    /// <summary>
    ///  Gets whether the next instruction is to be skipped.
    /// </summary>
    public bool Skipping => _skip;

    /// <summary>
    ///  Gets whether the next cycle starts an instruction.
    /// </summary>
    public bool IsInstructionBoundary => !_secondByte;

    /// <summary>
    ///  Resets the COP: the program counter, A, B, the carry, EN and G to 0, the D port to 0, the L port floating, the
    ///  SK latch set, and the timer cleared with its overflow set. RAM, Q, SIO and the stack keep their contents.
    /// </summary>
    public void Reset()
    {
        _pc = 0;
        A = 0;
        B = 0;
        Carry = false;
        _pins.WriteD(0);
        Enable = 0;
        _pins.WriteL(0, driven: false);
        WriteG(0);
        SkLatch = true;
        _pins.WriteSK(level: false);
        Timer = 0;
        TimerOverflow = true;
        _secondByte = false;
        _skip = false;
        _skipLbi = 0;
    }

    /// <summary>
    ///  Runs one instruction cycle.
    /// </summary>
    public void Step()
    {
        if ((Cycles & 3) == 0)
        {
            Timer++;
            if (Timer == 0)
            {
                TimerOverflow = true;
            }
        }

        if ((Enable & 1) == 0 && SkLatch)
        {
            // The SYNC pulse SK gives each cycle in shift register mode.
            _pins.WriteSK(level: false);
            _pins.WriteSK(level: true);
        }

        byte fetched = _rom[_pc];
        _pc = (_pc + 1) & AddressMask;
        if (!_secondByte)
        {
            _opcode = fetched;
        }

        if (!_secondByte && IsTwoBytes(_opcode))
        {
            _secondByte = true;
        }
        else if (_skip)
        {
            _skip = false;
            _secondByte = false;
        }
        else if (!_secondByte && _opcode is 0xBF or 0xFF)
        {
            // LQID and JID jump within the 256-byte block to the address A and M give, and take the byte there as the
            // operand; LQID returns.
            if (_opcode == 0xBF)
            {
                Push(_pc);
            }

            _pc = (_pc & 0x300) | (A << 4) | Memory;
            _secondByte = true;
        }
        else
        {
            Execute(fetched);
            if (_skipLbi > 0)
            {
                _skipLbi--;
            }

            _secondByte = false;
        }

        SerialTick();
        Cycles++;
    }

    private static bool IsTwoBytes(byte opcode) =>
        opcode is 0x23 or 0x33 or (>= 0x60 and <= 0x63) or (>= 0x68 and <= 0x6B);

    // M, the RAM digit B addresses.
    private byte Memory
    {
        get => _ram[B & RamMask];
        set => _ram[B & RamMask] = (byte)(value & 0xF);
    }

    private void Execute(byte operand)
    {
        byte opcode = _opcode;
        switch (opcode)
        {
            case 0x00:
                A = 0;
                break;
            case 0x01:
                SkipIf((Memory & 1) == 0);
                break;
            case 0x11:
                SkipIf((Memory & 2) == 0);
                break;
            case 0x03:
                SkipIf((Memory & 4) == 0);
                break;
            case 0x13:
                SkipIf((Memory & 8) == 0);
                break;
            case 0x02:
                A ^= Memory;
                break;
            case 0x04 or 0x14 or 0x24 or 0x34:
                ExchangeAndStep(opcode, up: true);
                break;
            case 0x05 or 0x15 or 0x25 or 0x35:
                A = Memory;
                B ^= (byte)(opcode & 0x30);
                break;
            case 0x06 or 0x16 or 0x26 or 0x36:
                (A, Memory) = (Memory, A);
                B ^= (byte)(opcode & 0x30);
                break;
            case 0x07 or 0x17 or 0x27 or 0x37:
                ExchangeAndStep(opcode, up: false);
                break;
            case 0x10:
                AddWithCarry(A ^ 0xF);
                break;
            case 0x12:
                // XABR: A and Br exchange, Br taking A's low two bits.
                (A, B) = ((byte)(B >> 4), (byte)(((A & 3) << 4) | (B & 0xF)));
                break;
            case 0x20:
                SkipIf(Carry);
                break;
            case 0x21:
                SkipIf(A == Memory);
                break;
            case 0x22:
                Carry = true;
                break;
            case 0x23:
                Execute23(operand);
                break;
            case 0x30:
                AddWithCarry(A);
                break;
            case 0x31:
                A = (byte)((A + Memory) & 0xF);
                break;
            case 0x32:
                Carry = false;
                break;
            case 0x33:
                Execute33(operand);
                break;
            case 0x40:
                A ^= 0xF;
                break;
            case 0x41:
                if (TimerOverflow)
                {
                    TimerOverflow = false;
                    _skip = true;
                }

                break;
            case 0x4C or 0x45 or 0x42 or 0x43:
                Memory &= (byte)~BitOf(opcode);
                break;
            case 0x4D or 0x47 or 0x46 or 0x4B:
                Memory |= BitOf(opcode);
                break;
            case 0x44:
                break;
            case 0x48:
                Pop();
                break;
            case 0x49:
                Pop();
                _skip = true;
                break;
            case 0x4A:
                A = (byte)((A + 10) & 0xF);
                break;
            case 0x4E:
                A = (byte)(B & 0xF);
                break;
            case 0x4F:
                ExchangeSerial();
                break;
            case 0x50:
                B = (byte)((B & 0x30) | A);
                break;
            case >= 0x51 and <= 0x5F:
                int sum = A + (opcode & 0xF);
                A = (byte)(sum & 0xF);
                SkipIf(sum > 0xF);
                break;
            case >= 0x60 and <= 0x63:
                _pc = ((opcode & 3) << 8) | operand;
                break;
            case >= 0x68 and <= 0x6B:
                Push(_pc);
                _pc = ((opcode & 3) << 8) | operand;
                break;
            case >= 0x70 and <= 0x7F:
                Memory = (byte)(opcode & 0xF);
                B = (byte)((B & 0x30) | ((B + 1) & 0xF));
                break;
            case 0xBF:
                // LQID's second cycle.
                WriteQ(operand);
                Pop();
                break;
            case 0xFF:
                // JID's second cycle.
                _pc = (_pc & 0x300) | operand;
                break;
            case >= 0x80:
                Jump(opcode);
                break;
            case (>= 0x08 and <= 0x0F) or (>= 0x18 and <= 0x1F) or (>= 0x28 and <= 0x2F) or (>= 0x38 and <= 0x3F):
                LoadB((byte)(((opcode & 0x30) | ((opcode + 1) & 0xF))));
                break;
            default:
                // $64-$67 and $6C-$6F do nothing.
                break;
        }
    }

    private void Execute23(byte operand)
    {
        switch (operand)
        {
            case <= 0x3F:
                A = _ram[operand & RamMask];
                break;
            case >= 0x80 and <= 0xBF:
                (A, _ram[operand & RamMask]) = (_ram[operand & RamMask], A);
                break;
            default:
                break;
        }
    }

    private void Execute33(byte operand)
    {
        switch (operand)
        {
            case 0x01:
                SkipIf((ReadG() & 1) == 0);
                break;
            case 0x11:
                SkipIf((ReadG() & 2) == 0);
                break;
            case 0x03:
                SkipIf((ReadG() & 4) == 0);
                break;
            case 0x13:
                SkipIf((ReadG() & 8) == 0);
                break;
            case 0x21:
                SkipIf(ReadG() == 0);
                break;
            case 0x28 or 0x29:
                // ININ and INIL: the COP421 has no IN port, and the Lisa's CKO is its oscillator output.
                A = 0;
                break;
            case 0x2A:
                A = ReadG();
                break;
            case 0x2C:
                Memory = (byte)(Q >> 4);
                A = (byte)(Q & 0xF);
                break;
            case 0x2E:
                byte l = _pins.ReadL();
                Memory = (byte)(l >> 4);
                A = (byte)(l & 0xF);
                break;
            case 0x3A:
                WriteG(Memory);
                break;
            case 0x3C:
                WriteQ((byte)((A << 4) | Memory));
                break;
            case 0x3E:
                _pins.WriteD((byte)(B & 0xF));
                break;
            case >= 0x50 and <= 0x5F:
                WriteG((byte)(operand & 0xF));
                break;
            case >= 0x60 and <= 0x6F:
                WriteEnable((byte)(operand & 0xF));
                break;
            case >= 0x80 and <= 0xBF:
                LoadB((byte)(operand & 0x3F));
                break;
            default:
                break;
        }
    }

    // The bit RMB or SMB names.
    private static byte BitOf(byte opcode) => opcode switch
    {
        0x4C or 0x4D => 1,
        0x45 or 0x47 => 2,
        0x42 or 0x46 => 4,
        _ => 8
    };

    // XIS and XDS: exchange A and M, step Bd, flip Br by r, and skip when Bd wraps.
    private void ExchangeAndStep(byte opcode, bool up)
    {
        (A, Memory) = (Memory, A);
        int digit = (B + (up ? 1 : -1)) & 0xF;
        B = (byte)(((B & 0x30) | digit) ^ (opcode & 0x30));
        SkipIf(digit == (up ? 0x0 : 0xF));
    }

    // ASC and CASC: A + M + C, the carry out to C, skipping on it.
    private void AddWithCarry(int addend)
    {
        int sum = addend + Memory + (Carry ? 1 : 0);
        Carry = sum > 0xF;
        A = (byte)(sum & 0xF);
        SkipIf(Carry);
    }

    // An LBI that follows an LBI is skipped.
    private void LoadB(byte value)
    {
        _skipLbi++;
        if (_skipLbi > 1)
        {
            return;
        }

        _skipLbi++;
        B = value;
    }

    private void Jump(byte opcode)
    {
        int page = _pc >> 6;
        if (page is 2 or 3)
        {
            _pc = (_pc & 0x380) | (opcode & 0x7F);
        }
        else if ((opcode & 0xC0) == 0xC0)
        {
            _pc = (_pc & 0x3C0) | (opcode & 0x3F);
        }
        else
        {
            // JSRP: to page 2.
            Push(_pc);
            _pc = 0x80 | (opcode & 0x3F);
        }
    }

    private void SkipIf(bool condition)
    {
        if (condition)
        {
            _skip = true;
        }
    }

    private void Push(int address)
    {
        _sc = _sb;
        _sb = _sa;
        _sa = address;
    }

    private void Pop()
    {
        _pc = _sa;
        _sa = _sb;
        _sb = _sc;
    }

    private byte ReadG() => (byte)(_pins.ReadG() & 0xF);

    private void WriteG(byte value)
    {
        G = value;
        _pins.WriteG(value);
    }

    private void WriteQ(byte value)
    {
        Q = value;
        if ((Enable & 4) != 0)
        {
            _pins.WriteL(value, driven: true);
        }
    }

    private void WriteEnable(byte value)
    {
        if (Enable == value)
        {
            return;
        }

        Enable = value;
        if ((value & 4) != 0)
        {
            _pins.WriteL(Q, driven: true);
        }
        else
        {
            _pins.WriteL(0, driven: false);
        }

        UpdateSk();
    }

    // XAS: A and SIO exchange, and the carry goes to the SK latch.
    private void ExchangeSerial()
    {
        (A, SerialRegister) = (SerialRegister, A);
        if (SkLatch != Carry)
        {
            SkLatch = Carry;
            UpdateSk();
        }
    }

    // SK is the SK latch in counter mode; in shift register mode it goes low here, and each cycle's SYNC pulse, low
    // then high as in MAME, leaves it high while the SK latch is set.
    private void UpdateSk() => _pins.WriteSK((Enable & 1) != 0 && SkLatch);

    private void SerialTick()
    {
        if ((Enable & 1) != 0)
        {
            // Counter mode: SO is EN3, and SIO counts down on each SI pulse.
            _pins.WriteSO((Enable & 8) != 0);
            _serialInput = ((_serialInput << 1) & 0xE) | (_pins.ReadSI() ? 1 : 0);
            if (_serialInput == 0xC)
            {
                SerialRegister = (byte)((SerialRegister - 1) & 0xF);
            }
        }
        else
        {
            // Shift register mode: SO is SIO's top bit while EN3 is set, and SI shifts in.
            _pins.WriteSO((Enable & 8) != 0 && (SerialRegister & 8) != 0);
            SerialRegister = (byte)(((SerialRegister << 1) | (_pins.ReadSI() ? 1 : 0)) & 0xF);
        }
    }
}
