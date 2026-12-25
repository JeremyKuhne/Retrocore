// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a Z80 ran between two instruction boundaries, from the bytes it fetched rather than memory read afterwards:
///  an instruction, or an interrupt's response, with the opcode a mode 0 device supplied.
/// </summary>
/// <remarks>
///  <para>
///   An instruction that rewrites its own opcode, or a stack push that lands on it, leaves memory that no longer says
///   what ran; an interrupt taken before an instruction runs a response, not that instruction. Both are told apart by
///   following the cycles: each opcode fetch, the acknowledge that reads a device's opcode, and whether the CPU is
///   taking an interrupt.
///  </para>
/// </remarks>
internal struct Z80Instruction
{
    private bool _otherStack;

    /// <summary>
    ///  Gets the prefix before the opcode: <c>$DD</c>, <c>$FD</c> or <c>$ED</c>, or 0 for none.
    /// </summary>
    internal byte Prefix { readonly get; private set; }

    /// <summary>
    ///  Gets how many <c>$DD</c> and <c>$FD</c> prefixes came before the opcode, each a byte the instruction takes.
    /// </summary>
    internal int IndexPrefixes { readonly get; private set; }

    /// <summary>
    ///  Gets the opcode: the byte after the prefix, or <c>$CB</c> for a bit instruction.
    /// </summary>
    internal byte Opcode { readonly get; private set; }

    /// <summary>
    ///  Gets whether the opcode has been fetched.
    /// </summary>
    internal bool HasOpcode { readonly get; private set; }

    /// <summary>
    ///  Gets whether this is an interrupt's or NMI's response rather than the instruction at PC.
    /// </summary>
    internal bool Interrupt { readonly get; private set; }

    /// <summary>
    ///  Gets whether a mode 0 device supplied the opcode, or a prefix before it, which then ran in place of the
    ///  instruction at PC.
    /// </summary>
    internal readonly bool Supplied => SuppliedBytes != 0;

    /// <summary>
    ///  Gets how many of the instruction's bytes a mode 0 device supplied in acknowledges; the rest, as a <c>CALL</c>'s
    ///  address or an opcode after a supplied prefix, the CPU reads from memory at PC.
    /// </summary>
    internal int SuppliedBytes { readonly get; private set; }

    /// <summary>
    ///  Gets whether this loads SP: <c>LD SP,nn</c>, <c>LD SP,HL</c>, <c>LD SP,IX</c>, <c>LD SP,IY</c> or
    ///  <c>LD SP,(nn)</c>, or one after which another processor runs, with its own.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   An index prefix before an opcode it does not change, as before <c>LD SP,nn</c>, is spent and the opcode runs.
    ///  </para>
    /// </remarks>
    internal readonly bool LoadsStackPointer =>
        _otherStack || (HasOpcode && (Prefix == 0xED ? Opcode == 0x7B : Opcode is 0x31 or 0xF9));

    /// <summary>
    ///  Gets the length of a call this is, as <see cref="Z80CallStack.CallLength"/> with a byte for each index prefix
    ///  spent before it, or 0.
    /// </summary>
    internal readonly int CallLength
    {
        get
        {
            int length = HasOpcode && Prefix != 0xED ? Z80CallStack.CallLength(Opcode) : 0;
            return length == 0 ? 0 : length + IndexPrefixes;
        }
    }

    /// <summary>
    ///  Gets the instruction at an address as memory holds it, for a tracker fed without the CPU's cycles.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The instruction.</returns>
    internal static Z80Instruction At(IDebugMemory memory, ushort address)
    {
        Z80Instruction instruction = default;
        for (int offset = 0; offset < 4 && !instruction.HasOpcode; offset++)
        {
            instruction.Fetched(memory.Peek((ushort)(address + offset)));
        }

        return instruction;
    }

    /// <summary>
    ///  Gets an interrupt's response, which pushes PC with no opcode of its own: an NMI, or mode 1 or 2.
    /// </summary>
    internal static Z80Instruction Response => new() { Interrupt = true };

    /// <summary>
    ///  Gets the response to a mode 0 interrupt, running the opcode the device supplied.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <returns>The response.</returns>
    internal static Z80Instruction SuppliedResponse(byte opcode)
    {
        Z80Instruction instruction = new() { Interrupt = true, SuppliedBytes = 1 };
        instruction.Fetched(opcode);
        return instruction;
    }

    /// <summary>
    ///  Gets this instruction as one after which another processor runs: its stack pointer isn't where this one's moved.
    /// </summary>
    /// <returns>The instruction.</returns>
    internal readonly Z80Instruction WithOtherStack() => this with { _otherStack = true };

    /// <summary>
    ///  Follows one T-state of the CPU.
    /// </summary>
    /// <param name="takingInterrupt">Whether the CPU is taking an interrupt, as its <c>IsTakingInterrupt</c>.</param>
    /// <param name="fetchedOpcode">Whether the T-state read an opcode, as its <c>FetchedOpcode</c>.</param>
    /// <param name="cycle">The T-state's bus activity, read only when it fetched an opcode.</param>
    /// <param name="mode">The interrupt mode as the instruction started.</param>
    internal void Observe(bool takingInterrupt, bool fetchedOpcode, in ProcessorCycle cycle, byte mode)
    {
        Interrupt |= takingInterrupt;
        if (!fetchedOpcode) { return; }
        if (cycle.Operation == BusOperation.InterruptAcknowledge)
        {
            // Modes 1 and 2 read a byte they do not run; mode 0 runs it.
            if (mode != 0) { return; }
            SuppliedBytes++;
        }
        else if (Interrupt && !Supplied)
        {
            // An NMI's fetch reads the interrupted opcode and discards it.
            return;
        }

        Fetched((byte)cycle.Value);
    }

    private void Fetched(byte value)
    {
        if (HasOpcode) { return; }
        if (Prefix == 0xED)
        {
            Opcode = value;
            HasOpcode = true;
        }
        else if (value is 0xDD or 0xFD)
        {
            // A prefix after an index prefix replaces it, and each is a byte of the instruction.
            Prefix = value;
            IndexPrefixes++;
        }
        else if (value == 0xED)
        {
            Prefix = value;
        }
        else
        {
            Opcode = value;
            HasOpcode = true;
        }
    }
}
