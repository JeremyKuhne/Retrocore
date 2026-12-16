// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The Model II's keyboard processor, an Intel 8021, running its ROM <c>65-1991</c> instruction by instruction with
///  its cycles counted, to check <see cref="Machines.Trs80.Trs80Model2Keyboard"/> against: the keys held on its
///  matrix, and the main board's latch, which T1 reads as full.
/// </summary>
/// <remarks>
///  <para>
///   Only the 8021's instructions are run, as MAME's <c>s_i8021_opcodes</c> lists them, with their cycles from Intel's
///   MCS-48 manual: one, or two for those of two bytes, jumps, calls, returns, <c>MOVP</c>, <c>JMPP</c> and the port
///   instructions. <c>$76</c>, the 8048's <c>JF1</c>, which MAME's 8021 lacks, is in the ROM's sending loop
///   (<c>$0131</c>); it is run as <c>JF1</c> with F1 clear, two bytes and two cycles, never jumping, which gives the
///   294 cycles the ROM's send is counted at. The timer counts every 32 cycles from <c>STRT T</c>, setting its flag
///   when it passes <c>$FF</c>; an instruction's own cycles count after it acts, so <c>STRT T</c>'s cycle is the
///   first the prescaler counts, where MAME's counts it before, one cycle sooner than MAME's for every count. No
///   script lands a <c>JTF</c> within that cycle of an overflow.
///  </para>
///  <para>
///   The ROM selects a row by writing the row's select code to port 4 (<c>$01F0</c>'s table), reads the row's keys on
///   port 0, low for a key down, and sends a code with <c>$011A</c>, whose stop bit (<c>$0124</c>) latches it on the
///   main board.
///  </para>
/// </remarks>
internal sealed class Intel8021Keyboard
{
    // Where the ROM's send routine starts, with the code in R5, and the instruction whose end latches it.
    private const int SendRoutine = 0x011A;
    private const int StopBit = 0x0124;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[64];
    private readonly byte[] _rows = new byte[12];
    private readonly byte[] _selects = new byte[16];
    private int _pc;
    private byte _a;
    private bool _carry;
    private int _sp;
    private byte _timer;
    private int _prescaler;
    private bool _timerRunning;
    private bool _timerFlag;
    private int _select = 0x0F;
    private byte _sending;
    private byte _port1 = 0xFF;

    /// <summary>
    ///  Creates the keyboard's processor as it comes out of reset.
    /// </summary>
    /// <param name="rom">The ROM, <c>65-1991</c>.</param>
    public Intel8021Keyboard(byte[] rom)
    {
        _rom = rom;

        // The row select codes, $01F0-$01FB, index the rows.
        _selects.AsSpan().Fill(0xFF);
        for (int row = 0; row < _rows.Length; row++) { _selects[_rom[0x1F0 + row] & 0x0F] = (byte)row; }
    }

    /// <summary>
    ///  Gets the cycles run since reset.
    /// </summary>
    public long Cycles { get; private set; }

    /// <summary>
    ///  Gets or sets whether the main board's latch holds a code, which T1 reads.
    /// </summary>
    public bool LatchFull { get; set; }

    /// <summary>
    ///  Gets the code last latched.
    /// </summary>
    public byte Latched { get; private set; }

    /// <summary>
    ///  Gets the RAM, for looking at the ROM's state.
    /// </summary>
    public ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Holds a key down or lets it go.
    /// </summary>
    /// <param name="position">The key's position: eight times its row, plus its bit.</param>
    /// <param name="down">Whether the key is down.</param>
    public void Hold(int position, bool down)
    {
        byte bit = (byte)(1 << (position & 7));
        if (down) { _rows[position >> 3] |= bit; } else { _rows[position >> 3] &= (byte)~bit; }
    }

    /// <summary>
    ///  Gets the address of the next instruction.
    /// </summary>
    public int Pc => _pc;

    /// <summary>
    ///  Runs one instruction.
    /// </summary>
    /// <returns>Whether the instruction latched a code on the main board.</returns>
    public bool Step()
    {
        int at = _pc;
        if (at == SendRoutine) { _sending = Register(5); }

        byte op = Fetch();
        int cycles = Execute(op);
        Count(cycles);

        if (at != StopBit) { return false; }
        Latched = _sending;
        LatchFull = true;
        return true;
    }

    private byte Fetch()
    {
        byte value = _rom[_pc & 0x3FF];
        _pc = (_pc + 1) & 0x3FF;
        return value;
    }

    private byte Register(int register) => _ram[register];

    private void SetRegister(int register, byte value) => _ram[register] = value;

    private byte Indirect(int register) => _ram[_ram[register] & 0x3F];

    private void SetIndirect(int register, byte value) => _ram[_ram[register] & 0x3F] = value;

    private void Count(int cycles)
    {
        Cycles += cycles;
        if (!_timerRunning) { return; }
        _prescaler += cycles;
        while (_prescaler >= 32)
        {
            _prescaler -= 32;
            if (++_timer == 0) { _timerFlag = true; }
        }
    }

    private void Add(byte value, bool withCarry)
    {
        int sum = _a + value + (withCarry && _carry ? 1 : 0);
        _carry = sum > 0xFF;
        _a = (byte)sum;
    }

    private void Call(int target)
    {
        // The stack is in RAM from $08, two bytes each: the return address's low byte, then its high bits.
        _ram[8 + (_sp * 2)] = (byte)_pc;
        _ram[9 + (_sp * 2)] = (byte)(_pc >> 8);
        _sp = (_sp + 1) & 7;
        _pc = target;
    }

    private int Jump(bool taken)
    {
        byte target = Fetch();
        if (taken) { _pc = ((_pc - 1) & 0x300) | target; }
        return 2;
    }

    private byte ReadRow() =>
        _select < 16 && _selects[_select] != 0xFF ? (byte)~_rows[_selects[_select]] : (byte)0xFF;

    private int Execute(byte op)
    {
        switch (op)
        {
            case 0x00: return 1;
            case 0x03: Add(Fetch(), withCarry: false); return 2;
            case 0x07: _a--; return 1;
            case 0x08: _a = ReadRow(); return 2;
            case 0x09: _a = _port1; return 2;
            case 0x0A: _a = 0xFF; return 2;
            case 0x13: Add(Fetch(), withCarry: true); return 2;
            case 0x16: return Jump(TakeTimerFlag());
            case 0x17: _a++; return 1;
            case 0x23: _a = Fetch(); return 2;
            case 0x27: _a = 0; return 1;
            case 0x37: _a = (byte)~_a; return 1;
            case 0x39: _port1 = _a; return 2;
            case 0x3A: return 2;
            case 0x3C: _select = _a & 0x0F; return 2;
            case 0x42: _a = _timer; return 1;
            case 0x43: _a |= Fetch(); return 2;
            case 0x46: return Jump(!LatchFull);
            case 0x47: _a = (byte)((_a << 4) | (_a >> 4)); return 1;
            case 0x53: _a &= Fetch(); return 2;
            case 0x55: _timerRunning = true; _prescaler = 0; return 1;
            case 0x56: return Jump(LatchFull);
            case 0x62: _timer = _a; return 1;
            case 0x65: _timerRunning = false; return 1;
            case 0x67:
            {
                bool carry = (_a & 1) != 0;
                _a = (byte)((_a >> 1) | (_carry ? 0x80 : 0));
                _carry = carry;
                return 1;
            }

            case 0x76: Fetch(); return 2;
            case 0x77: _a = (byte)((_a >> 1) | (_a << 7)); return 1;
            case 0x83:
                _sp = (_sp - 1) & 7;
                _pc = (_ram[8 + (_sp * 2)] | (_ram[9 + (_sp * 2)] << 8)) & 0x3FF;
                return 2;
            case 0x90: return 2;
            case 0x96: return Jump(_a != 0);
            case 0x97: _carry = false; return 1;
            case 0xA3: _a = _rom[(_pc & 0x300) | _a]; return 2;
            case 0xA7: _carry = !_carry; return 1;
            case 0xB0: case 0xB1: SetIndirect(op & 1, Fetch()); return 2;
            case 0xB3: _pc = (_pc & 0x300) | _rom[(_pc & 0x300) | _a]; return 2;
            case 0xC6: return Jump(_a == 0);
            case 0xD3: _a ^= Fetch(); return 2;
            case 0xE6: return Jump(!_carry);
            case 0xE7: _a = (byte)((_a << 1) | (_a >> 7)); return 1;
            case 0xF6: return Jump(_carry);
            case 0xF7:
            {
                bool carry = (_a & 0x80) != 0;
                _a = (byte)((_a << 1) | (_carry ? 1 : 0));
                _carry = carry;
                return 1;
            }
        }

        int r = op & 7;
        int i = op & 1;
        switch (op & 0xF8)
        {
            case 0x18: SetRegister(r, (byte)(Register(r) + 1)); return 1;
            case 0x28: { byte value = Register(r); SetRegister(r, _a); _a = value; return 1; }
            case 0x48: _a |= Register(r); return 1;
            case 0x58: _a &= Register(r); return 1;
            case 0x68: Add(Register(r), withCarry: false); return 1;
            case 0x78: Add(Register(r), withCarry: true); return 1;
            case 0xA8: SetRegister(r, _a); return 1;
            case 0xB8: SetRegister(r, Fetch()); return 2;
            case 0xD8: _a ^= Register(r); return 1;
            case 0xE8:
            {
                byte value = (byte)(Register(r) - 1);
                SetRegister(r, value);
                return Jump(value != 0);
            }

            case 0xF8: _a = Register(r); return 1;
        }

        switch (op & 0xFE)
        {
            case 0x10: SetIndirect(i, (byte)(Indirect(i) + 1)); return 1;
            case 0x20: { byte value = Indirect(i); SetIndirect(i, _a); _a = value; return 1; }
            case 0x30:
            {
                byte value = Indirect(i);
                SetIndirect(i, (byte)((value & 0xF0) | (_a & 0x0F)));
                _a = (byte)((_a & 0xF0) | (value & 0x0F));
                return 1;
            }

            case 0x40: _a |= Indirect(i); return 1;
            case 0x50: _a &= Indirect(i); return 1;
            case 0x60: Add(Indirect(i), withCarry: false); return 1;
            case 0x70: Add(Indirect(i), withCarry: true); return 1;
            case 0xA0: SetIndirect(i, _a); return 1;
            case 0xD0: _a ^= Indirect(i); return 1;
            case 0xF0: _a = Indirect(i); return 1;
        }

        switch (op & 0x1F)
        {
            case 0x04: _pc = ((op >> 5) << 8) | Fetch(); return 2;
            case 0x14: { int target = ((op >> 5) << 8) | Fetch(); Call(target & 0x3FF); return 2; }
        }

        throw new InvalidOperationException($"The 8021 has no instruction ${op:X2} (at ${(_pc - 1) & 0x3FF:X3}).");
    }

    private bool TakeTimerFlag()
    {
        bool flag = _timerFlag;
        _timerFlag = false;
        return flag;
    }
}
