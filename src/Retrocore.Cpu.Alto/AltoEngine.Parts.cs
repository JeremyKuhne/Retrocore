// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoEngine<THost>
{
    /// <summary>
    ///  Gets <c>&lt;-DISP</c>: IR bits 8-15, with bits 0-7 ones if IR's index field (bits 6-7) is nonzero and bit 8 is
    ///  set, else zeros (section 3.4).
    /// </summary>
    private ushort Displacement
    {
        get
        {
            int displacement = _ir & 0xFF;
            return (ushort)(((_ir >> 8) & 3) != 0 && (_ir & 0x80) != 0 ? 0xFF00 | displacement : displacement);
        }
    }

    /// <summary>
    ///  Gets IR bit 12, the arithmetic instruction's no-load bit: <c>DNS</c> then neither stores R nor changes CARRY.
    /// </summary>
    private bool NoLoad => (_ir & 0x8) != 0;

    /// <summary>
    ///  The lowest task-specific F1 (10B-17B) that goes to the host rather than the engine: the emulator keeps
    ///  <c>SWMODE</c> through <c>ESRB&lt;-</c> and hands over <c>RSNF</c> and <c>STARTF</c>; another RAM-related task
    ///  keeps the control RAM's four (sections 3.4, 8.1, appendix A).
    /// </summary>
    private static int FirstHostFunction1(bool emulator, bool ramRelated) =>
        emulator ? AltoFunction1.ReadHostNumber : ramRelated ? 12 : 8;

    /// <summary>
    ///  <c>DNS</c>'s shifter and Nova carry and skip (sections 3.1 and 3.4). The manual gives the Nova's behavior,
    ///  not the hardware's; this is a model that gives every rule of section 3.1. The carry into the shift is the
    ///  instruction's CY field applied to CARRY (none, Z, O or C), complemented if the ALU carried in the instruction
    ///  that loaded L: the arithmetic functions' "carry complemented if the addition generates a carry". A left or
    ///  right shift then rotates the 17 bits through it; a swap or no shift leaves it. The skip is section 3.1's sensor
    ///  on the 16-bit result and that carry.
    /// </summary>
    private ushort NovaShift(int function1, out bool carry, out bool skip)
    {
        bool carryIn = ((_ir >> 4) & 3) switch
        {
            0 => _carry,
            1 => false,
            2 => true,
            _ => !_carry,
        };

        carryIn ^= _aluCarry;
        ushort result;
        switch (function1)
        {
            case AltoFunction1.LeftShift1:
                result = (ushort)((_l << 1) | (carryIn ? 1 : 0));
                carry = (_l & 0x8000) != 0;
                break;
            case AltoFunction1.RightShift1:
                result = (ushort)((_l >> 1) | (carryIn ? 0x8000 : 0));
                carry = (_l & 1) != 0;
                break;
            case AltoFunction1.LeftCycle8:
                result = (ushort)((_l << 8) | (_l >> 8));
                carry = carryIn;
                break;
            default:
                result = _l;
                carry = carryIn;
                break;
        }

        int sk = _ir & 7;
        skip = ((sk & 1) != 0) ^ (((sk & 4) != 0 && result == 0) || ((sk & 2) != 0 && !carry));
        return result;
    }

    /// <summary>
    ///  <c>IDISP</c>'s 16-way dispatch on IR (section 3.4).
    /// </summary>
    private int IrDispatch()
    {
        if ((_ir & 0x8000) != 0)
        {
            return ((_ir >> 6) & 3) ^ 3;
        }

        switch ((_ir >> 13) & 3)
        {
            case 0:
                return (_ir >> 11) & 3;
            case 1:
                return 4;
            case 2:
                return 5;
        }

        int function = (_ir >> 8) & 0xF;
        return function switch
        {
            0 => 1,
            1 => 0,
            6 => 0xE,
            0xE => 6,
            _ => function,
        };
    }

    /// <summary>
    ///  <c>ACSOURCE</c>'s dispatch on IR (section 3.4).
    /// </summary>
    private int AcSourceDispatch()
    {
        if ((_ir & 0x8000) != 0)
        {
            return ((_ir >> 6) & 3) ^ 3;
        }

        if (((_ir >> 13) & 3) != 3)
        {
            return (_ir >> 10) & 1;
        }

        return ((_ir >> 8) & 0x1F) switch
        {
            0 => 2,
            1 => 5,
            2 => 3,
            3 => 6,
            4 => 7,
            9 or 10 => 4,
            0xE => 1,
            0x1F => 0xF,
            _ => 0xE,
        };
    }

    /// <summary>
    ///  Starts a memory reference. True memory is read now, both words, so that the reference's fetches return what
    ///  was there before its stores (section 2.3's double-word exchange); a refresh (<c>MAR&lt;-</c> with RSELECT 37B)
    ///  reads nothing.
    /// </summary>
    private void StartMemoryReference(int task, ushort address, bool extended, bool refresh)
    {
        _mar = address;
        _memoryTask = task;
        _memoryExtended = extended;
        _memoryCycle = 1;
        _fetches = 0;
        _stores = 0;
        if (!refresh && address < IoPage)
        {
            _firstWord = _host.ReadMemory(task, address, extended);
            _secondWord = _host.ReadMemory(task, (ushort)(address ^ 1), extended);
        }
    }

    /// <summary>
    ///  Reads <c>&lt;-MD</c>: the reference's first fetch is the word at MAR, later ones the word at MAR XOR 1.
    /// </summary>
    private ushort ReadMemoryData()
    {
        if (_mar >= IoPage)
        {
            return _host.ReadMemory(_memoryTask, _fetches == 0 ? _mar : (ushort)(_mar ^ 1), _memoryExtended);
        }

        return _fetches == 0 ? _firstWord : _secondWord;
    }

    private AltoMicroinstruction Fetch(AltoMicrocodeBank bank, int address) => new(bank switch
    {
        AltoMicrocodeBank.Rom0 => _rom0[address],
        AltoMicrocodeBank.Rom1 when _rom1 is not null => _rom1[address],
        AltoMicrocodeBank.Ram1 => _ram[1][address],
        AltoMicrocodeBank.Ram2 => _ram[2][address],
        _ => _ram[0][address],
    });

    /// <summary>
    ///  <c>SWMODE</c>'s bank switch, by the configuration, the bank the task runs in, and NEXT bits 1 and 2 of the
    ///  address it goes to (section 8.4's tables).
    /// </summary>
    private AltoMicrocodeBank SwitchBank(AltoMicrocodeBank current, int next)
    {
        bool next1 = (next & 0x100) != 0;
        bool next2 = (next & 0x80) != 0;
        switch (_configuration)
        {
            case AltoControlStoreConfiguration.OneKRam:
                return current == AltoMicrocodeBank.Rom0 ? AltoMicrocodeBank.Ram0 : AltoMicrocodeBank.Rom0;
            case AltoControlStoreConfiguration.TwoKRom:
                return current switch
                {
                    AltoMicrocodeBank.Rom1 => next1 ? AltoMicrocodeBank.Ram0 : AltoMicrocodeBank.Rom0,
                    AltoMicrocodeBank.Ram0 => next1 ? AltoMicrocodeBank.Rom1 : AltoMicrocodeBank.Rom0,
                    _ => next1 ? AltoMicrocodeBank.Rom1 : AltoMicrocodeBank.Ram0,
                };

            default:
                if (!next1)
                {
                    return next2
                        ? (current == AltoMicrocodeBank.Ram2 ? AltoMicrocodeBank.Ram1 : AltoMicrocodeBank.Ram2)
                        : (current == AltoMicrocodeBank.Rom0 ? AltoMicrocodeBank.Ram0 : AltoMicrocodeBank.Rom0);
                }

                return current switch
                {
                    AltoMicrocodeBank.Rom0 => next2 ? AltoMicrocodeBank.Ram0 : AltoMicrocodeBank.Ram1,
                    AltoMicrocodeBank.Ram0 => AltoMicrocodeBank.Ram1,
                    _ => AltoMicrocodeBank.Ram0,
                };
        }
    }

    /// <summary>
    ///  <c>RDRAM</c>'s read, in the control RAM's form (section 8.2): address bits 2-3 choose the RAM bank (3K RAM;
    ///  bank 3 is undefined, and this engine reads it as all ones), bit 4 the ROM, bit 5 the half, bits 6-15 the word.
    ///  The ROM is addressed only by the micro program counter, so it gives ROM0's word at the address being fetched
    ///  (8.8, which says only ROM0 can be read this way and knows no way to read ROM1). In the 3K RAM, BANKSEL picks
    ///  the RAM bank read.
    /// </summary>
    private ushort ReadControlStore(ushort controlAddress, int fetchAddress)
    {
        uint word;
        if ((controlAddress & 0x0800) != 0)
        {
            word = _rom0[fetchAddress];
        }
        else
        {
            int bank = RamBank(controlAddress);
            if (bank < 0)
            {
                return 0xFFFF;
            }

            word = _ram[bank][controlAddress & NextMask];
        }

        word ^= AltoMicroinstruction.ControlRamComplementedBits;
        return (ushort)((controlAddress & 0x0400) != 0 ? word >> 16 : word);
    }

    /// <summary>
    ///  <c>WRTRAM</c>'s write of both halves, in the control RAM's form (section 8.2). The manual doesn't say what a
    ///  write addressed to the ROM or to the undefined RAM bank 3 does; here it does nothing.
    /// </summary>
    private void WriteControlRam(ushort controlAddress, ushort high, ushort low)
    {
        int bank = RamBank(controlAddress);
        if ((controlAddress & 0x0800) != 0 || bank < 0)
        {
            return;
        }

        _ram[bank][controlAddress & NextMask] =
            (((uint)high << 16) | low) ^ AltoMicroinstruction.ControlRamComplementedBits;
    }

    private int RamBank(ushort controlAddress)
    {
        if (_configuration != AltoControlStoreConfiguration.ThreeKRam)
        {
            return 0;
        }

        int bank = (controlAddress >> 12) & 3;
        return bank == 3 ? -1 : bank;
    }
}
