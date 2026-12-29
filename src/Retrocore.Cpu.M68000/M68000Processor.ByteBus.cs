// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

// The 68008's 8-bit bus (M68000 User's Manual, section 4). A micro-program is built with two byte cycles where the
// 68000's has a word's, so the 68000 runs none of this.
public sealed partial class M68000Processor<TBus>
{
    // Adds a word's two cycles, the even address's byte first.
    private void EmitBytes(M68000MicroKind kind, M68000Access access)
    {
        (M68000MicroKind upper, M68000MicroKind lower) = kind switch
        {
            M68000MicroKind.Read => (M68000MicroKind.ReadUpper, M68000MicroKind.ReadLower),
            M68000MicroKind.Write => (M68000MicroKind.WriteUpper, M68000MicroKind.WriteLower),
            M68000MicroKind.Prefetch => (M68000MicroKind.PrefetchUpper, M68000MicroKind.PrefetchLower),
            _ => (M68000MicroKind.PrefetchUpper, M68000MicroKind.PrefetchLastLower)
        };

        _program[_count++] = new(upper, Action: default, First: 0, Second: 0, access);
        _program[_count++] = new(lower, Action: default, First: 0, Second: 0, access);
    }

    // Performs one byte cycle of a word. A word at an odd address is an address error before either cycle, as on the
    // 68000. The manual doesn't say which address a bus error in the second cycle stacks: this stacks the byte's own.
    private void MoveByte(M68000Micro micro)
    {
        M68000Access access = micro.Access;
        switch (micro.Kind)
        {
            case M68000MicroKind.ReadUpper:
            case M68000MicroKind.ReadLower:
            {
                bool lower = micro.Kind == M68000MicroKind.ReadLower;
                uint address = (access & M68000Access.Next) != 0 ? _address + 2 : _address;
                if (!ReadByte(address, lower, (access & M68000Access.Program) != 0, out ushort word))
                {
                    return;
                }

                _data = (access & M68000Access.High) != 0
                    ? (_data & 0xFFFF) | ((uint)word << 16)
                    : (_data & 0xFFFF_0000) | word;

                return;
            }

            case M68000MicroKind.WriteUpper:
            case M68000MicroKind.WriteLower:
                WriteByte(access, lower: micro.Kind == M68000MicroKind.WriteLower);
                return;
            default:
            {
                bool lower = micro.Kind != M68000MicroKind.PrefetchUpper;
                if (ReadByte(_pc, lower, program: true, out ushort word))
                {
                    TakePrefetch(word, last: micro.Kind == M68000MicroKind.PrefetchLastLower, access);
                }

                return;
            }
        }
    }

    // Reads one byte of the word at an address; true once the lower byte completes it.
    private bool ReadByte(uint address, bool lower, bool program, out ushort word)
    {
        word = 0;
        if ((address & 1) != 0)
        {
            AddressError(address, read: true, program);
            return false;
        }

        uint byteAddress = lower ? address + 1 : address;
        M68000BusAccess cycle = M68000BusAccess.CreateByteUnchecked(FunctionCode(program), byteAddress);
        BusResponse response = _bus.Read(address & 0xFF_FFFE, cycle, out ushort value);
        EndCycle(response);
        if (response.Ending == BusEnding.BusError)
        {
            GroupZero(BusErrorVector, byteAddress, read: true, program);
            return false;
        }

        if (!lower)
        {
            _upperByte = cycle.ByteOf(value);
            return false;
        }

        word = (ushort)((_upperByte << 8) | cycle.ByteOf(value));
        return true;
    }

    // Writes one byte of the latch's word, on both halves of the data as every byte write goes.
    private void WriteByte(M68000Access access, bool lower)
    {
        uint address = (access & M68000Access.Next) != 0 ? _address + 2 : _address;
        if ((address & 1) != 0)
        {
            AddressError(address, read: false, program: false);
            return;
        }

        uint byteAddress = lower ? address + 1 : address;
        ushort word = (access & M68000Access.High) != 0 ? (ushort)(_data >> 16) : (ushort)_data;
        int value = lower ? word & 0xFF : word >> 8;
        BusResponse response = _bus.Write(
            address & 0xFF_FFFE,
            M68000BusAccess.CreateByteUnchecked(FunctionCode(program: false), byteAddress),
            (ushort)(value * 0x0101));

        EndCycle(response);
        if (response.Ending == BusEnding.BusError)
        {
            GroupZero(BusErrorVector, byteAddress, read: false, program: false);
            return;
        }

        if (lower && (access & M68000Access.Release) != 0)
        {
            _ir = _heldIr;
        }
    }
}
