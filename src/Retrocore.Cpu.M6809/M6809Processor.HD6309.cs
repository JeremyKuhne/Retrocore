// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M6809.M6809ConditionCode;

namespace Retrocore.Cpu.M6809;

// What the HD6309 adds. The instructions, their flags and cycles are from "The 6309 Book" (Burke & Burke) and the
// "HD63B09EP Technical Reference Guide" (Simpson and DeKok); what those leave out or have wrong is from David Banks's
// "Undocumented 6309 Behaviours", which was tested on real chips.
public sealed partial class M6809Processor<TBus>
{
    // The vector of the undefined instruction and division by zero trap.
    private const ushort TrapVector = 0xFFF0;

    // The native mode addresses direct and extended operands without the 6809's internal cycle, and OIM and the like
    // never have one.
    private bool SkipsAddressDelay(in M6809Registers r) =>
        r.IsNative || _state.Operation == M6809Operation.MemoryImmediate;

    private void DecodeHD6309Page0(byte opcode)
    {
        switch (opcode)
        {
            case 0x14:
                _state.Operation = M6809Operation.ExtendedInherent;
                _state.Remaining = 3;
                return;
            case 0x15 or 0x18 or 0x1B or 0x38 or 0x3E or 0x87 or 0x8F or 0xC7 or 0xCF:
            case 0x41 or 0x42 or 0x45 or 0x4B or 0x4E or 0x51 or 0x52 or 0x55 or 0x5B or 0x5E:
                StartTrap(HD6309Mode.IllegalInstruction);
                return;
            case 0x01 or 0x02 or 0x05 or 0x0B:
            case 0x61 or 0x62 or 0x65 or 0x6B:
            case 0x71 or 0x72 or 0x75 or 0x7B:
                BeginAddressed(M6809AddressPhase.LeadingOperand, M6809Operation.MemoryImmediate);
                return;
            case 0xCD:
                _state.Operation = M6809Operation.LoadQuad;
                return;
        }

        DecodeOpcode(opcode);
        ref M6809Registers r = ref _state.Registers;
        if (!r.IsNative || _state.Operation != M6809Operation.Inherent || opcode == 0x13) { return; }

        // The native mode has ABX in one cycle rather than three, and the others in one fewer than the 6809.
        _state.Remaining = opcode == 0x3A ? (byte)0 : (byte)(_state.Remaining - 1);
        if (_state.Remaining == 0) { ExecuteInherent(ref r); }
    }

    private void DecodeHD6309Prefixed(byte page, byte opcode)
    {
        M6809AddressPhase phase = (opcode >> 4) switch
        {
            0x9 or 0xD => M6809AddressPhase.DirectFetch,
            0xA or 0xE => M6809AddressPhase.IndexedPostbyte,
            0xB or 0xF => M6809AddressPhase.ExtendedHigh,
            _ => M6809AddressPhase.Ready
        };

        M6809Operation operation = page == 0x10
            ? GetHD6309Page10Operation(opcode, immediate: phase == M6809AddressPhase.Ready)
            : GetHD6309Page11Operation(opcode, immediate: phase == M6809AddressPhase.Ready);

        switch (operation)
        {
            case M6809Operation.None:
                StartTrap(HD6309Mode.IllegalInstruction);
                return;
            case M6809Operation.SoftwareInterrupt:
                _state.Effective = page == 0x10 ? (ushort)0xFFF4 : (ushort)0xFFF2;
                break;
            case M6809Operation.BitTransfer:
                phase = M6809AddressPhase.LeadingOperand;
                break;
            case M6809Operation.ExtendedInherent:
                if (_state.Registers.IsNative)
                {
                    ExecuteExtendedInherent(ref _state.Registers);
                    return;
                }

                _state.Remaining = 1;
                break;
        }

        BeginAddressed(phase, operation);
    }

    // None for an undefined opcode.
    private static M6809Operation GetHD6309Page10Operation(byte opcode, bool immediate)
    {
        switch (opcode)
        {
            case >= 0x21 and <= 0x2F:
                return M6809Operation.BranchLong;
            case >= 0x30 and <= 0x37:
                return M6809Operation.InterRegister;
            case 0x38 or 0x3A:
                return M6809Operation.PushWord;
            case 0x39 or 0x3B:
                return M6809Operation.PullWord;
            case 0x3F:
                return M6809Operation.SoftwareInterrupt;
            case 0x40 or 0x43 or 0x44 or (>= 0x46 and <= 0x4A) or 0x4C or 0x4D or 0x4F:
            case 0x53 or 0x54 or 0x56 or 0x59 or 0x5A or 0x5C or 0x5D or 0x5F:
                return M6809Operation.ExtendedInherent;
            case 0xCE:
                return M6809Operation.Immediate16Load;
            case < 0x80:
                return M6809Operation.None;
        }

        int low = opcode & 0x0F;
        if (opcode >= 0xC0)
        {
            // The immediate forms are LDS alone, taken above.
            return immediate
                ? M6809Operation.None
                : low switch
                {
                    0xC => M6809Operation.LoadQuad,
                    0xD => M6809Operation.StoreQuad,
                    0xE => M6809Operation.MemoryRead16,
                    0xF => M6809Operation.MemoryWrite16,
                    _ => M6809Operation.None
                };
        }

        return low switch
        {
            0x3 or 0xC => immediate ? M6809Operation.Immediate16Alu : M6809Operation.MemoryAlu16,
            0x6 => M6809Operation.LoadWord,
            0x7 => immediate ? M6809Operation.None : M6809Operation.StoreWord,
            0xD => M6809Operation.None,
            0xE => immediate ? M6809Operation.Immediate16Load : M6809Operation.MemoryRead16,
            0xF => immediate ? M6809Operation.None : M6809Operation.MemoryWrite16,
            _ => M6809Operation.ExtendedAlu16
        };
    }

    // None for an undefined opcode.
    private static M6809Operation GetHD6309Page11Operation(byte opcode, bool immediate)
    {
        switch (opcode)
        {
            case >= 0x30 and <= 0x37:
                return M6809Operation.BitTransfer;
            case >= 0x38 and <= 0x3B:
                return M6809Operation.BlockTransfer;
            case 0x3C or 0x3D:
                return M6809Operation.ModeImmediate;
            case 0x3F:
                return M6809Operation.SoftwareInterrupt;
            case 0x43 or 0x4A or 0x4C or 0x4D or 0x4F or 0x53 or 0x5A or 0x5C or 0x5D or 0x5F:
                return M6809Operation.ExtendedInherent;
            case < 0x80:
                return M6809Operation.None;
        }

        int low = opcode & 0x0F;
        return low switch
        {
            0x0 or 0x1 or 0x6 or 0xB => M6809Operation.ExtendedRead8,
            0x7 when !immediate => M6809Operation.ExtendedWrite8,
            0x3 or 0xC when opcode < 0xC0 => immediate ? M6809Operation.Immediate16Alu : M6809Operation.MemoryAlu16,
            0xD or 0xE or 0xF when opcode < 0xC0 => M6809Operation.MultiplyDivide,
            _ => M6809Operation.None
        };
    }

    private void StartTrap(HD6309Mode error)
    {
        _state.Registers.MD |= (byte)error;
        _state.Effective = TrapVector;
        _state.AddressPhase = M6809AddressPhase.Ready;
        _state.Operation = M6809Operation.SoftwareInterrupt;
        _state.Step = 0;
    }

    // The mode bits of an indexed postbyte with bit 7 set. Each mode's internal cycles count the one that ,R has. The
    // Technical Reference Guide has native mode's shorter times for the direct modes alone.
    private void DecodeHD6309Indexed(ref M6809Registers r, byte postbyte, ushort index)
    {
        bool native = r.IsNative && !_state.Indirect;
        int mode = postbyte & 0x0F;
        if (mode == 15 || (mode == 0 && _state.Indirect))
        {
            DecodeHD6309IndexedW(ref r, postbyte);
            return;
        }

        // Auto-increment and auto-decrement of S arm NMI as loading S does.
        if ((postbyte & 0x6C) == 0x60) { _state.NmiArmed = true; }

        int cycles;
        switch (mode)
        {
            case 0:
                SetIndexRegister(ref r, postbyte, (ushort)(index + 1));
                cycles = native ? 2 : 3;
                break;
            case 1:
                SetIndexRegister(ref r, postbyte, (ushort)(index + 2));
                cycles = native ? 3 : 4;
                break;
            case 2 when !_state.Indirect:
                index--;
                SetIndexRegister(ref r, postbyte, index);
                cycles = native ? 2 : 3;
                break;
            case 3:
                index -= 2;
                SetIndexRegister(ref r, postbyte, index);
                cycles = native ? 3 : 4;
                break;
            case 4:
                cycles = 1;
                break;
            case 5:
                index = (ushort)(index + unchecked((sbyte)r.B));
                cycles = 2;
                break;
            case 6:
                index = (ushort)(index + unchecked((sbyte)r.A));
                cycles = 2;
                break;
            case 7:
                index = (ushort)(index + unchecked((sbyte)r.E));
                cycles = 2;
                break;
            case 10:
                index = (ushort)(index + unchecked((sbyte)r.F));
                cycles = 2;
                break;
            case 11:
                index = (ushort)(index + r.D);
                cycles = native ? 3 : 5;
                break;
            case 14:
                index = (ushort)(index + r.W);
                cycles = native ? 2 : 5;
                break;
            case 8 or 12:
                _state.AddressPhase = M6809AddressPhase.IndexedOffset8;
                return;
            case 9 or 13:
                _state.AddressPhase = M6809AddressPhase.IndexedWordHigh;
                return;
            default:
                // ,-R indirect.
                StartTrap(HD6309Mode.IllegalInstruction);
                return;
        }

        _state.Effective = index;
        _state.Remaining = (byte)cycles;
        _state.AddressPhase = M6809AddressPhase.InternalDelay;
    }

    // The modes that take W, and [address], in the postbytes the other registers leave: %1xx01111 and, indirect,
    // %1xx10000.
    private void DecodeHD6309IndexedW(ref M6809Registers r, byte postbyte)
    {
        ushort address = r.W;
        bool native = r.IsNative && !_state.Indirect;
        int cycles = 1;
        switch (postbyte)
        {
            case 0x8F or 0x90:
                break;
            case 0x9F or 0xAF or 0xB0:
                _state.AddressPhase = M6809AddressPhase.IndexedWordHigh;
                return;
            case 0xCF or 0xD0:
                r.W = (ushort)(address + 2);
                cycles = native ? 2 : 4;
                break;
            case 0xEF or 0xF0:
                address -= 2;
                r.W = address;
                cycles = native ? 2 : 4;
                break;
            default:
                StartTrap(HD6309Mode.IllegalInstruction);
                return;
        }

        _state.Effective = address;
        _state.Remaining = (byte)cycles;
        _state.AddressPhase = M6809AddressPhase.InternalDelay;
    }

    private void ApplyHD6309IndexedWord(in M6809Registers r, ushort word)
    {
        bool native = r.IsNative && !_state.Indirect;
        (ushort start, int cycles) = _state.Postbyte switch
        {
            0x9F => ((ushort)0, 1),

            // The three cycles every indirection adds follow for [n,W], where neither document's figure has them.
            0xAF or 0xB0 => (r.W, native ? 1 : 4),
            _ when (_state.Postbyte & 0x0F) == 13 => (r.PC, native ? 2 : 4),
            _ => (GetIndexRegister(in r, _state.Postbyte), native ? 2 : 3)
        };

        _state.Effective = (ushort)(start + word);
        _state.Remaining = (byte)cycles;
        _state.AddressPhase = M6809AddressPhase.InternalDelay;
    }

    private void AdvanceHD6309Operation(ref M6809Registers r)
    {
        switch (_state.Operation)
        {
            case M6809Operation.ExtendedInherent:
                if (--_state.Remaining == 0) { ExecuteExtendedInherent(ref r); }
                return;
            case M6809Operation.InterRegister:
                if (_state.Step == 0)
                {
                    _state.Postbyte = ReadOperand(opcode: false);
                    _state.Step = 1;
                    return;
                }

                ApplyInterRegister(ref r, _state.Postbyte);
                Complete();
                return;
            case M6809Operation.PushWord:
                AdvancePushWord(ref r, system: _state.Opcode == 0x38);
                return;
            case M6809Operation.PullWord:
                AdvancePullWord(ref r, system: _state.Opcode == 0x39);
                return;
            case M6809Operation.ExtendedRead8:
                ApplyExtendedAlu8(ref r, _state.Opcode < 0x90 || (_state.Opcode & 0xF0) == 0xC0
                    ? ReadOperand(opcode: false)
                    : BusRead(_state.Effective));

                Complete();
                return;
            case M6809Operation.ExtendedWrite8:
                byte store = _state.Opcode < 0xC0 ? r.E : r.F;
                BusWrite(_state.Effective, store);
                SetNZ8(ref r, store);
                r.CC &= unchecked((byte)~Overflow);
                Complete();
                return;
            case M6809Operation.LoadWord:
                if (!ReadWordOperand(immediate: _state.Opcode < 0x90)) { return; }
                r.W = _state.Effective;
                SetNZ16(ref r, r.W);
                r.CC &= unchecked((byte)~Overflow);
                Complete();
                return;
            case M6809Operation.StoreWord:
                if (_state.Step == 0)
                {
                    BusWrite(_state.Effective, r.E);
                    _state.Step = 1;
                    return;
                }

                BusWrite((ushort)(_state.Effective + 1), r.F);
                SetNZ16(ref r, r.W);
                r.CC &= unchecked((byte)~Overflow);
                Complete();
                return;
            case M6809Operation.ExtendedAlu16:
                if (_state.Step < 2)
                {
                    if (!ReadWordOperand(immediate: _state.Opcode < 0x90)) { return; }
                    _state.Step = 2;
                    if (!r.IsNative) { return; }
                }

                ApplyExtendedAlu16(ref r, _state.Effective);
                Complete();
                return;
            case M6809Operation.LoadQuad:
                byte quad = _state.Page == 0
                    ? ReadOperand(opcode: false)
                    : BusRead((ushort)(_state.Effective + _state.Step));

                _state.Wide = (_state.Wide << 8) | quad;
                if (++_state.Step < 4) { return; }

                // Z is from the high word alone (Banks's 6309 wiki). He has V unchanged too; here only the
                // immediate form leaves it, as the functional program has the others clear it.
                r.Q = _state.Wide;
                SetNZ16(ref r, r.D);
                if (_state.Page != 0) { r.CC &= unchecked((byte)~Overflow); }
                Complete();
                return;
            case M6809Operation.StoreQuad:
                BusWrite((ushort)(_state.Effective + _state.Step), (byte)(r.Q >> (24 - (_state.Step * 8))));
                if (++_state.Step < 4) { return; }
                SetNZ32(ref r, r.Q);
                r.CC &= unchecked((byte)~Overflow);
                Complete();
                return;
            case M6809Operation.MultiplyDivide:
                AdvanceMultiplyDivide(ref r);
                return;
            case M6809Operation.MemoryImmediate:
                AdvanceMemoryImmediate(ref r);
                return;
            case M6809Operation.BitTransfer:
                AdvanceBitTransfer(ref r);
                return;
            case M6809Operation.BlockTransfer:
                AdvanceBlockTransfer(ref r);
                return;
            default:
                AdvanceModeImmediate(ref r);
                return;
        }
    }

    // Reads a 16-bit operand over two cycles into the address latch, true once it is there.
    private bool ReadWordOperand(bool immediate)
    {
        if (_state.Step == 0)
        {
            _state.High = immediate ? ReadOperand(opcode: false) : BusRead(_state.Effective);
            _state.Step = 1;
            return false;
        }

        byte low = immediate ? ReadOperand(opcode: false) : BusRead((ushort)(_state.Effective + 1));
        _state.Effective = (ushort)((_state.High << 8) | low);
        return true;
    }

    private void ExecuteExtendedInherent(ref M6809Registers r)
    {
        byte operation = (byte)(_state.Opcode & 0x0F);
        bool low = _state.Opcode >= 0x50;
        if (_state.Page == 0)
        {
            // SEXW extends W's sign into D, as the technical reference has it; the book has F into W.
            r.D = (r.W & 0x8000) != 0 ? (ushort)0xFFFF : (ushort)0;
            SetNZ32(ref r, r.Q);
        }
        else if (_state.Page == 0x10)
        {
            ushort result = Unary16(ref r, operation, low ? r.W : r.D);
            if (low) { r.W = result; }
            else { r.D = result; }
        }
        else
        {
            byte result = Unary(ref r, operation, low ? r.F : r.E);
            if (low) { r.F = result; }
            else { r.E = result; }
        }

        Complete();
    }

    private void AdvancePushWord(ref M6809Registers r, bool system)
    {
        switch (_state.Step)
        {
            case 0:
            case 1:
                _state.Step++;
                return;
            case 2:
                PushByte(ref r, system, r.F);
                _state.Step = 3;
                return;
            default:
                PushByte(ref r, system, r.E);
                Complete();
                return;
        }
    }

    private void AdvancePullWord(ref M6809Registers r, bool system)
    {
        switch (_state.Step)
        {
            case 0:
                _state.Step = 1;
                return;
            case 1:
                r.E = PullByte(ref r, system);
                _state.Step = 2;
                return;
            case 2:
                r.F = PullByte(ref r, system);
                _state.Step = 3;
                return;
            default:
                Complete();
                return;
        }
    }

    private void AdvanceMemoryImmediate(ref M6809Registers r)
    {
        int operation = _state.Opcode & 0x0F;
        switch (_state.Step)
        {
            case 0:
                _state.High = BusRead(_state.Effective);
                _state.Step = 1;
                return;
            case 1:
                _state.High = operation switch
                {
                    0x1 => (byte)(_state.High | _state.Operand),
                    0x5 => (byte)(_state.High ^ _state.Operand),
                    _ => (byte)(_state.High & _state.Operand)
                };

                SetNZ8(ref r, _state.High);
                r.CC &= unchecked((byte)~Overflow);
                _state.Step = 2;
                return;
            default:
                // TIM writes nothing back.
                if (operation != 0xB) { BusWrite(_state.Effective, _state.High); }
                Complete();
                return;
        }
    }

    // The postbyte has the register in bits 6-7 (CC, A, B, and none), the source's bit in 3-5 and the destination's in
    // 0-2: memory's and then the register's, but for STBT.
    private void AdvanceBitTransfer(ref M6809Registers r)
    {
        byte postbyte = _state.Operand;
        bool store = _state.Opcode == 0x37;
        int memoryBit = store ? postbyte & 7 : (postbyte >> 3) & 7;
        int registerBit = store ? (postbyte >> 3) & 7 : postbyte & 7;
        int register = postbyte >> 6;
        int value = register switch { 0 => r.CC, 1 => r.A, 2 => r.B, _ => 0 };
        switch (_state.Step)
        {
            case 0:
                _state.High = BusRead(_state.Effective);
                _state.Step = 1;
                return;
            case 1 when store:
                int bit = (value >> registerBit) & 1;
                _state.High = (byte)((_state.High & ~(1 << memoryBit)) | (bit << memoryBit));
                _state.Step = 2;
                return;
            case 1:
                int mask = 1 << registerBit;
                int memory = ((_state.High >> memoryBit) & 1) << registerBit;
                int result = _state.Opcode switch
                {
                    0x30 => value & (memory | ~mask),
                    0x31 => value & ~memory,
                    0x32 => value | memory,
                    0x33 => value | (memory ^ mask),
                    0x34 => value ^ memory,
                    0x35 => value ^ memory ^ mask,
                    _ => (value & ~mask) | memory
                };

                if (register == 0) { r.CC = (byte)result; }
                else if (register == 1) { r.A = (byte)result; }
                else if (register == 2) { r.B = (byte)result; }
                Complete();
                return;
            default:
                BusWrite(_state.Effective, _state.High);
                Complete();
                return;
        }
    }

    // Six cycles, then a read, an internal cycle and a write a byte. An interrupt after the read abandons the byte and
    // leaves PC on the instruction, which goes on from the registers once the handler returns (Banks's 6309 wiki).
    private void AdvanceBlockTransfer(ref M6809Registers r)
    {
        switch (_state.Step)
        {
            case 0:
                _state.Postbyte = ReadOperand(opcode: false);
                _state.Step = 1;
                return;
            case 1:
                if ((_state.Postbyte >> 4) > 4 || (_state.Postbyte & 0x0F) > 4)
                {
                    r.CC &= unchecked((byte)~Zero);
                    StartTrap(HD6309Mode.IllegalInstruction);
                    return;
                }

                _state.Step = 2;
                return;
            case 2:
                _state.Step = 3;
                return;
            case 3:
                if (r.W == 0)
                {
                    r.CC |= (byte)Zero;
                    Complete();
                    return;
                }

                _state.Step = 4;
                return;
            case 4:
                _state.Operand = BusRead(ReadInterRegister(in r, _state.Postbyte >> 4));
                _state.Step = 5;
                return;
            case 5:
                if (UnmaskedInterruptReady(_state.PendingNmi))
                {
                    r.PC -= 3;
                    r.CC &= unchecked((byte)~Zero);
                    Complete();
                    return;
                }

                _state.Step = 6;
                return;
            default:
                // Either register steps before the other's is used, so TFM X+,X+ writes the byte after the one it read.
                int source = _state.Postbyte >> 4;
                int destination = _state.Postbyte & 0x0F;
                int step = _state.Opcode == 0x39 ? -1 : 1;
                if (_state.Opcode != 0x3B)
                {
                    WriteInterRegister(ref r, source, (ushort)(ReadInterRegister(in r, source) + step));
                }

                ushort address = ReadInterRegister(in r, destination);
                BusWrite(address, _state.Operand);
                if (_state.Opcode != 0x3A)
                {
                    WriteInterRegister(ref r, destination, (ushort)(address + step));
                }

                r.W--;
                if (r.W != 0)
                {
                    _state.Step = 4;
                    return;
                }

                r.CC |= (byte)Zero;
                Complete();
                return;
        }
    }

    private void AdvanceModeImmediate(ref M6809Registers r)
    {
        const byte Errors = (byte)(HD6309Mode.IllegalInstruction | HD6309Mode.DivisionByZero);
        const byte Modes = (byte)(HD6309Mode.Native | HD6309Mode.FastInterruptStacksAll);
        switch (_state.Step)
        {
            case 0:
                _state.High = ReadOperand(opcode: false);
                _state.Step = 1;
                return;
            case 1 when _state.Opcode == 0x3C:
                // BITMD tests the two error bits and clears those it tests. The Book has it set N and clear V too,
                // but the functional program expects both left as they were.
                byte tested = (byte)(r.MD & _state.High & Errors);
                r.CC = (byte)(tested == 0 ? r.CC | (byte)Zero : r.CC & ~(byte)Zero);
                r.MD &= (byte)~(_state.High & Errors);
                Complete();
                return;
            case 1:
                _state.Step = 2;
                return;
            default:
                r.MD = (byte)((r.MD & ~Modes) | (_state.High & Modes));
                Complete();
                return;
        }
    }

    // MULD, DIVD and DIVQ read their operand, then spend internal cycles the operands' signs and the result decide
    // (Banks's 6309 wiki).
    private void AdvanceMultiplyDivide(ref M6809Registers r)
    {
        bool immediate = _state.Opcode < 0x90;
        int operation = _state.Opcode & 0x0F;
        if (_state.Step < 2)
        {
            if (operation == 0xD)
            {
                _state.Effective = immediate ? ReadOperand(opcode: false) : BusRead(_state.Effective);
            }
            else if (!ReadWordOperand(immediate))
            {
                return;
            }

            _state.Step = 2;
            _state.Remaining = (byte)GetMultiplyDivideCycles(in r, operation, _state.Effective);
            return;
        }

        if (--_state.Remaining > 0) { return; }

        switch (operation)
        {
            case 0xD:
                if (_state.Effective == 0)
                {
                    r.CC = (byte)((r.CC & ~(byte)(Negative | Overflow)) | (byte)Zero);
                    StartTrap(HD6309Mode.DivisionByZero);
                    return;
                }

                DivideD(ref r, unchecked((sbyte)_state.Effective));
                break;
            case 0xE:
                if (_state.Effective == 0)
                {
                    r.CC = (byte)((r.CC & ~(byte)Overflow) | (byte)(Negative | Zero));
                    StartTrap(HD6309Mode.DivisionByZero);
                    return;
                }

                DivideQ(ref r, unchecked((short)_state.Effective));
                break;
            default:
                // Z is from the high word alone (Banks's 6309 wiki).
                r.Q = (uint)(unchecked((short)r.D) * unchecked((short)_state.Effective));
                SetNZ16(ref r, r.D);
                r.CC &= unchecked((byte)~Carry);
                break;
        }

        Complete();
    }

    private static int GetMultiplyDivideCycles(in M6809Registers r, int operation, ushort operand)
    {
        bool negativeD = (r.D & 0x8000) != 0;
        if (operation == 0xF) { return negativeD || (operand & 0x8000) != 0 ? 26 : 24; }

        // The trap has two more internal cycles of its own.
        if (operand == 0) { return 2; }
        if (operation == 0xD)
        {
            int divisor = Math.Abs((int)unchecked((sbyte)operand));
            int quotient = Math.Abs((int)unchecked((short)r.D)) / divisor;
            return 22
                + (negativeD ? 1 : 0)
                + ((operand & 0x80) != 0 ? 1 : 0)
                - (quotient > 0xFF ? 13 : quotient > 0x7F ? 1 : 0);
        }

        long wideDivisor = Math.Abs((long)unchecked((short)operand));
        long wideQuotient = Math.Abs((long)unchecked((int)r.Q)) / wideDivisor;
        return 30
            + (negativeD ? 1 : 0)
            + ((operand & 0x8000) != 0 ? 1 : 0)
            - (wideQuotient > 0xFFFF ? 21 : 0);
    }

    private static void DivideD(ref M6809Registers r, sbyte divisor)
    {
        int dividend = unchecked((short)r.D);
        int quotient = dividend / divisor;
        int magnitude = Math.Abs(quotient);
        int flags = r.CC & ~(byte)(Negative | Zero | Overflow | Carry);
        if (magnitude > 0xFF)
        {
            // The quotient does not fit even unsigned: D is left as the dividend's magnitude.
            r.D = (ushort)Math.Abs(dividend);
            r.CC = (byte)(flags | (byte)Overflow | (dividend < 0 ? (byte)Negative : 0));
            return;
        }

        r.A = (byte)(dividend % divisor);
        if (magnitude > 0x7F)
        {
            // The quotient does not fit signed: B is its magnitude.
            r.B = (byte)magnitude;
            r.CC = (byte)(flags | (byte)(Negative | Overflow) | (magnitude & 1));
            return;
        }

        r.B = (byte)quotient;
        int newFlags = flags
            | (quotient < 0 ? (byte)Negative : 0)
            | (quotient == 0 ? (byte)Zero : 0)
            | (quotient & 1);

        r.CC = (byte)newFlags;
    }

    private static void DivideQ(ref M6809Registers r, short divisor)
    {
        long dividend = unchecked((int)r.Q);
        long quotient = dividend / divisor;
        long magnitude = Math.Abs(quotient);
        int flags = r.CC & ~(byte)(Negative | Zero | Overflow | Carry);
        if (magnitude > 0xFFFF)
        {
            r.Q = (uint)Math.Abs(dividend);
            r.CC = (byte)(flags | (byte)Overflow | (dividend < 0 ? (byte)Negative : 0));
            return;
        }

        r.D = (ushort)(dividend % divisor);
        if (magnitude > 0x7FFF)
        {
            // Unlike DIVD, N is clear.
            r.W = (ushort)magnitude;
            r.CC = (byte)(flags | (byte)Overflow | (int)(magnitude & 1));
            return;
        }

        r.W = (ushort)quotient;
        int newFlags = flags
            | (quotient < 0 ? (byte)Negative : 0)
            | (quotient == 0 ? (byte)Zero : 0)
            | (int)(quotient & 1);

        r.CC = (byte)newFlags;
    }

    private void ApplyExtendedAlu8(ref M6809Registers r, byte value)
    {
        bool accumulatorE = _state.Opcode < 0xC0;
        byte accumulator = accumulatorE ? r.E : r.F;
        switch (_state.Opcode & 0x0F)
        {
            case 0x0:
                accumulator = Subtract8(ref r, accumulator, value, borrowIn: false);
                break;
            case 0x1:
                _ = Subtract8(ref r, accumulator, value, borrowIn: false);
                return;
            case 0x6:
                accumulator = value;
                SetNZ8(ref r, value);
                r.CC &= unchecked((byte)~Overflow);
                break;
            default:
                accumulator = Add8(ref r, accumulator, value, carryIn: false);
                break;
        }

        if (accumulatorE) { r.E = accumulator; }
        else { r.F = accumulator; }
    }

    private void ApplyExtendedAlu16(ref M6809Registers r, ushort value)
    {
        bool carry = (r.CC & (byte)Carry) != 0;
        switch (_state.Opcode & 0x0F)
        {
            case 0x0:
                r.W = Subtract16(ref r, r.W, value, borrowIn: false);
                return;
            case 0x1:
                _ = Subtract16(ref r, r.W, value, borrowIn: false);
                return;
            case 0x2:
                r.D = Subtract16(ref r, r.D, value, carry);
                return;
            case 0x4:
                r.D = SetLogic16(ref r, (ushort)(r.D & value));
                return;
            case 0x5:
                _ = SetLogic16(ref r, (ushort)(r.D & value));
                return;
            case 0x8:
                r.D = SetLogic16(ref r, (ushort)(r.D ^ value));
                return;
            case 0x9:
                r.D = Add16(ref r, r.D, value, carry);
                return;
            case 0xA:
                r.D = SetLogic16(ref r, (ushort)(r.D | value));
                return;
            default:
                r.W = Add16(ref r, r.W, value);
                return;
        }
    }

    private static ushort Unary16(ref M6809Registers r, byte operation, ushort value)
    {
        const byte All = (byte)(Negative | Zero | Overflow | Carry);
        int carryIn = r.CC & (byte)Carry;
        int carry = carryIn;
        int overflow = 0;
        ushort result;
        switch (operation)
        {
            case 0x0:
                result = (ushort)-value;
                overflow = value == 0x8000 ? (byte)Overflow : 0;
                carry = value != 0 ? 1 : 0;
                break;
            case 0x3:
                result = (ushort)~value;
                carry = 1;
                break;
            case 0x4:
                result = (ushort)(value >> 1);
                overflow = r.CC & (byte)Overflow;
                carry = value & 1;
                break;
            case 0x6:
                result = (ushort)((value >> 1) | (carryIn << 15));
                overflow = r.CC & (byte)Overflow;
                carry = value & 1;
                break;
            case 0x7:
                result = (ushort)((value >> 1) | (value & 0x8000));
                overflow = r.CC & (byte)Overflow;
                carry = value & 1;
                break;
            case 0x8:
            case 0x9:
                result = (ushort)((value << 1) | (operation == 0x9 ? carryIn : 0));
                overflow = ((value ^ result) & 0x8000) != 0 ? (byte)Overflow : 0;
                carry = value >> 15;
                break;
            case 0xA:
                result = (ushort)(value - 1);
                overflow = value == 0x8000 ? (byte)Overflow : 0;
                break;
            case 0xC:
                result = (ushort)(value + 1);
                overflow = value == 0x7FFF ? (byte)Overflow : 0;
                break;
            case 0xD:
                result = value;
                break;
            default:
                result = 0;
                carry = 0;
                break;
        }

        int newFlags = (r.CC & ~All)
            | ((result & 0x8000) != 0 ? (byte)Negative : 0)
            | (result == 0 ? (byte)Zero : 0)
            | overflow
            | carry;

        r.CC = (byte)newFlags;
        return result;
    }

    // ADDR to CMPR ($1030-$1037): the second register is the left operand and takes the result, and decides the width.
    private void ApplyInterRegister(ref M6809Registers r, byte postbyte)
    {
        int source = postbyte >> 4;
        int destination = postbyte & 0x0F;
        int operation = _state.Opcode & 0x07;
        bool carry = (operation & 1) != 0 && (r.CC & (byte)Carry) != 0;
        ushort result;
        if (destination < 8)
        {
            ushort left = ReadInterRegister(in r, destination);
            ushort right = ReadInterRegister(in r, source);
            result = operation switch
            {
                0 or 1 => Add16(ref r, left, right, carry),
                2 or 3 => Subtract16(ref r, left, right, carry),
                4 => SetLogic16(ref r, (ushort)(left & right)),
                5 => SetLogic16(ref r, (ushort)(left | right)),
                6 => SetLogic16(ref r, (ushort)(left ^ right)),
                _ => Subtract16(ref r, left, right, borrowIn: false)
            };
        }
        else
        {
            byte left = ReadInterRegister8(in r, destination);
            byte right = ReadInterRegister8(in r, source);
            byte half = (byte)(r.CC & (byte)HalfCarry);
            result = operation switch
            {
                0 or 1 => Add8(ref r, left, right, carry),
                2 or 3 => Subtract8(ref r, left, right, carry),
                4 => SetLogic8(ref r, (byte)(left & right)),
                5 => SetLogic8(ref r, (byte)(left | right)),
                6 => SetLogic8(ref r, (byte)(left ^ right)),
                _ => Subtract8(ref r, left, right, borrowIn: false)
            };

            r.CC = (byte)((r.CC & ~(byte)HalfCarry) | half);
        }

        if (operation != 7) { WriteInterRegister(ref r, destination, result); }
    }

    // The registers move at once. An 8-bit register reaches both halves of a 16-bit one; A and E, and DP, take a
    // 16-bit register's high byte, B, F and CC its low one.
    private void ApplyHD6309TransferExchange(ref M6809Registers r, byte postbyte, bool transfer)
    {
        int source = postbyte >> 4;
        int destination = postbyte & 0x0F;
        ushort sourceValue = ReadTransfer(in r, source);
        ushort destinationValue = ReadTransfer(in r, destination);
        WriteTransfer(ref r, destination, sourceValue);
        if (!transfer) { WriteTransfer(ref r, source, destinationValue); }
    }

    private static ushort ReadTransfer(in M6809Registers r, int code) =>
        code < 8 ? ReadInterRegister(in r, code) : (ushort)(ReadInterRegister8(in r, code) * 0x0101);

    private void WriteTransfer(ref M6809Registers r, int code, ushort value) =>
        WriteInterRegister(ref r, code, code is 8 or 11 or 14 ? (ushort)(value >> 8) : value);

    // A register of an inter-register instruction as 16 bits: an 8-bit accumulator reads as the pair it is in. DP's low
    // byte on real chips is an internal register, the last value written back among others (Banks's 6309 wiki); here it
    // is zero.
    private static ushort ReadInterRegister(in M6809Registers r, int code) => code switch
    {
        0 or 8 or 9 => r.D,
        1 => r.X,
        2 => r.Y,
        3 => r.U,
        4 => r.S,
        5 => r.PC,
        6 or 14 or 15 => r.W,
        7 => r.V,
        10 => r.CC,
        11 => (ushort)(r.DP << 8),
        _ => 0
    };

    private static byte ReadInterRegister8(in M6809Registers r, int code) => code switch
    {
        8 => r.A,
        9 => r.B,
        10 => r.CC,
        11 => r.DP,
        14 => r.E,
        15 => r.F,
        _ => (byte)ReadInterRegister(in r, code)
    };

    // Codes 12 and 13 are the zero register, which keeps nothing.
    private void WriteInterRegister(ref M6809Registers r, int code, ushort value)
    {
        switch (code)
        {
            case 6:
                r.W = value;
                return;
            case 7:
                r.V = value;
                return;
            case 14:
                r.E = (byte)value;
                return;
            case 15:
                r.F = (byte)value;
                return;
            default:
                SetTransferRegister(ref r, (byte)code, value);
                return;
        }
    }

    private static byte SetLogic8(ref M6809Registers r, byte value)
    {
        SetNZ8(ref r, value);
        r.CC &= unchecked((byte)~Overflow);
        return value;
    }

    private static ushort SetLogic16(ref M6809Registers r, ushort value)
    {
        SetNZ16(ref r, value);
        r.CC &= unchecked((byte)~Overflow);
        return value;
    }

    private static void SetNZ32(ref M6809Registers r, uint value)
    {
        int flags = (r.CC & ~(byte)(Negative | Zero))
            | ((value & 0x8000_0000) != 0 ? (byte)Negative : 0)
            | (value == 0 ? (byte)Zero : 0);

        r.CC = (byte)flags;
    }
}
