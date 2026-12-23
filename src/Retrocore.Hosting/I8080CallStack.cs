// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The 8080's and 8085's calls and interrupts, found by watching the stack fall by two as each instruction ends, and
///  pruned when their return address leaves the stack.
/// </summary>
/// <remarks>
///  <para>
///   A call is <c>CALL</c>, a conditional call, <c>RST</c>, the 8080's undocumented <c>CALL</c> aliases or the 8085's
///   <c>RSTV</c>, when the word pushed is the address after it. An interrupt, which the target reports, pushes the
///   address of the instruction it comes before; the opcode there did not run, so it is not judged. An INTR runs the
///   opcode its device supplies instead, judged as fetched: its <c>RST</c> or <c>CALL</c> (whose address the CPU reads
///   from memory at PC) is the interrupt's frame, its <c>PUSH</c> none. Instructions are judged by the opcode the CPU
///   fetched, not memory read afterwards. <c>PUSH</c> also lowers SP by two and is neither. <c>LXI SP</c> and
///   <c>SPHL</c> load SP, which ends no call: a frame whose return address's last byte to be pulled is then off the
///   stack is suspended, to the contract <see cref="CallFrames"/> states.
///  </para>
/// </remarks>
internal sealed class I8080CallStack : FrameTracker
{
    private readonly IDebugMemory _memory;
    private readonly bool _is8085;

    /// <summary>
    ///  Tracks the calls of a CPU.
    /// </summary>
    /// <param name="memory">The memory the stack is in.</param>
    /// <param name="is8085">Whether the CPU is the 8085, whose undocumented opcodes differ from the 8080's.</param>
    internal I8080CallStack(IDebugMemory memory, bool is8085)
        : base(pageStack: false, pointsAtLastByte: true)
    {
        _memory = memory;
        _is8085 = is8085;
    }

    /// <summary>
    ///  Records what an instruction did to the stack, given the frames before and after it.
    /// </summary>
    /// <param name="before">The registers as the instruction started.</param>
    /// <param name="after">The registers as it ended.</param>
    /// <param name="interrupt">
    ///  Whether it was an interrupt response, such as an acknowledged <c>RST</c>, rather than the instruction at PC.
    /// </param>
    /// <param name="opcode">
    ///  The opcode the CPU fetched: the instruction's, or the one a device supplied in an interrupt's acknowledge; null
    ///  for a response that fetches none, as the 8085's TRAP. A tracker fed without the CPU's cycles leaves it null for
    ///  an instruction, which then reads it from memory.
    /// </param>
    internal void Complete(in DebugFrame before, in DebugFrame after, bool interrupt, byte? opcode = null)
    {
        ushort pc = (ushort)before.ProgramCounter;
        byte? ran = interrupt && opcode is null ? null : opcode ?? _memory.Peek(pc);

        // LXI SP,nn and SPHL load SP, whether the program or a device ran them.
        bool load = ran is 0x31 or 0xF9;
        Calls.Moved(before.StackPointer, after.StackPointer, stack: 0, load);
        StackPointer = after.StackPointer;
        if (load || ((before.StackPointer - after.StackPointer) & 0xFFFF) != 2) { return; }

        // A response that fetches nothing pushes the interrupted PC. A device's opcode runs in place of the instruction
        // at PC: its RST pushes the interrupted PC, its CALL PC past the address the CPU then reads from memory there,
        // and its PUSH a register, which is no frame. The program's call pushes the address after it.
        ushort stored = Word(after.StackPointer);
        int length = ran is { } fetched ? CallLength(fetched, _is8085) : 1;
        ushort expected = (ushort)(pc + (interrupt ? length - 1 : length));
        if (length != 0 && stored == expected)
        {
            Calls.Push(before, stored, stack: 0, after.StackPointer, interrupt);
        }
    }

    /// <summary>
    ///  Gets the length of a call instruction, or 0 for another: 3 for <c>CALL</c>, the conditional calls and the
    ///  8080's undocumented <c>CALL</c>s at $DD, $ED and $FD; 1 for <c>RST</c> and the 8085's <c>RSTV</c>.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <param name="is8085">Whether the CPU is the 8085, where $DD, $ED and $FD are not calls and $CB is RSTV.</param>
    /// <returns>The length.</returns>
    internal static int CallLength(byte opcode, bool is8085) => opcode switch
    {
        0xCD or 0xC4 or 0xCC or 0xD4 or 0xDC or 0xE4 or 0xEC or 0xF4 or 0xFC => 3,
        0xDD or 0xED or 0xFD => is8085 ? 0 : 3,
        0xCB => is8085 ? 1 : 0,
        _ when (opcode & 0xC7) == 0xC7 => 1,
        _ => 0
    };

    /// <summary>
    ///  Gets the call at an address: where it goes and its length.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The address.</param>
    /// <returns>The call, or null when the instruction there is none.</returns>
    internal static (uint Target, int Length)? CallAt(IDebugMemory memory, uint address)
    {
        byte opcode = memory.Peek(address);
        return CallLength(opcode, is8085: false) switch
        {
            3 => ((ushort)(memory.Peek((ushort)(address + 1)) | (memory.Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode & 0x38), 1),
            _ => null
        };
    }

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) => Word(frame.Slot) == frame.Return;

    private ushort Word(int address) => (ushort)(_memory.Peek((ushort)address) | (_memory.Peek((ushort)(address + 1)) << 8));
}
