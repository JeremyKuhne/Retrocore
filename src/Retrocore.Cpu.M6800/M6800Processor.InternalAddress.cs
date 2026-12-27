// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus>
{
    /// <summary>
    ///  Gets what an MC6800 put on the address bus in the cycle that has just run without using it, while VMA was low
    ///  (Table 8 of the <i>MC6800 Microcomputer System Design Data</i>, 1976, pages 35 to 38). It is worked out when asked
    ///  for, so that running a cycle doesn't pay for it.
    /// </summary>
    /// <returns>
    ///  The address, or the last access's while the processor resets, halts or waits and in the interrupt sequence's
    ///  other internal cycles than its tenth, and the address kept when the registers have been set since.
    /// </returns>
    private ushort InternalAddress()
    {
        ref M6800Registers r = ref _state.Registers;
        int cycle = _state.Cycle;
        byte opcode = _state.Opcode;

        // The interrupt's tenth cycle is taken to be as SWI's.
        if (IsTakingInterrupt) { return cycle == 10 ? r.S : _state.BusAddress; }
        if (cycle == 0 || IsResetting || _state.Halted || _state.Waiting) { return _state.BusAddress; }

        // DEX, INX and TXS start from X, and DEX, INX and TSX end with the new X; the rest have the stack pointer.
        if (opcode is < 0x20 or (>= 0x30 and < 0x40))
        {
            bool isIndex = opcode is 0x08 or 0x09 || opcode == (cycle == 3 ? 0x35 : 0x30);
            return isIndex ? r.X : r.S;
        }

        // A branch has the address after it, then the one it goes to, taken or not.
        if (opcode < 0x30) { return cycle == 3 ? r.PC : _state.Effective; }

        // BSR has the return address, the stack pointer after it stacks that, and at its end PC is the subroutine's.
        if (opcode == 0x8D) { return cycle == 6 ? r.S : r.PC; }
        if (opcode == 0xBD) { return cycle == 7 ? r.S : (ushort)(r.PC - 1); }

        // Indexed: X, the sum without its carry, then the sum. JSR has the stack pointer, X and the
        // sum without its carry after it stacks.
        if ((opcode >> 4) is 6 or 10 or 14)
        {
            int step = opcode == 0xAD && cycle > 5 ? cycle - 4 : cycle;
            if (step == 2) { return r.S; }
            if (step == 3) { return r.X; }
            if (step == 4) { return (ushort)((r.X & 0xFF00) | (_state.Effective & 0xFF)); }
        }

        return _state.Effective;
    }
}
