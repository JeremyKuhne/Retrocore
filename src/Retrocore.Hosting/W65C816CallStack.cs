// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks the W65C816's near and far calls and interrupts on its bank-zero stack.
/// </summary>
/// <remarks>
///  WDC W65C816S Table 5-7: a push writes at S and then lowers it, with return addresses stacked high byte first.
///  BRK, COP and hardware interrupts stack P below the return address. COP counts as a call in the debugger.
/// </remarks>
internal sealed class W65C816CallStack : FrameTracker
{
    private readonly Func<uint, byte> _peek;

    /// <summary>
    ///  Creates the tracker over the machine's physical bank-zero memory.
    /// </summary>
    /// <param name="peek">Reads a byte without side effects.</param>
    internal W65C816CallStack(Func<uint, byte> peek)
        : base(pageStack: false, pointsAtLastByte: false) => _peek = peek;

    /// <summary>
    ///  Records what a completed instruction, interrupt or reset did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="sequence">What ran between them.</param>
    /// <param name="opcode">The executed opcode, ignored for interrupt and reset sequences.</param>
    internal void Complete(
        in W65C816Registers before,
        in W65C816Registers after,
        W65C816Sequence sequence,
        byte opcode)
    {
        int stackBefore = before.StackPointer, stackAfter = after.StackPointer;
        bool load = sequence == W65C816Sequence.Instruction && opcode is 0x1B or 0x9A or 0xFB; // TCS, TXS, XCE
        byte? accessiblePage = after.Emulation ? (byte)1 : null;
        if (sequence == W65C816Sequence.Reset)
        {
            Reset();
            Calls.AccessiblePage = accessiblePage;
            StackPointer = stackAfter;
            return;
        }

        StackPointer = stackAfter;
        if (load)
        {
            Calls.Loaded(stackBefore, stackAfter, stack: 0, accessiblePage);
            return;
        }

        Calls.AccessiblePage = accessiblePage;
        int interruptBytes = before.Emulation ? 2 : 3;
        (int length, int returnBytes, bool stacksStatus, bool interrupt) = sequence switch
        {
            W65C816Sequence.Interrupt => (0, interruptBytes, true, true),
            W65C816Sequence.Instruction => opcode switch
            {
                0x20 or 0xFC => (3, 2, false, false), // JSR
                0x22 => (4, 3, false, false), // JSL
                0x00 or 0x02 => (2, interruptBytes, true, opcode == 0x00), // BRK and COP
                _ => default
            },
            _ => default
        };

        bool wrapsPage = before.Emulation
            && (sequence != W65C816Sequence.Instruction || !W65C816Stack.UsesLinearAddressing(opcode));

        int movement = before.Emulation
            ? unchecked((sbyte)(stackAfter - stackBefore))
            : unchecked((short)(stackAfter - stackBefore));

        bool crossedEmulationPage = before.Emulation && stackBefore + movement != stackAfter;
        Calls.MovedBy(stackBefore, stackAfter, movement, stack: 0, wrapsPage, pushesFrame: returnBytes != 0);
        if (crossedEmulationPage && wrapsPage && movement < 0)
        {
            // A wrapped push may have reused the old stack. A call just made gets its own observed slot below.
            Calls.Forget(stack: 0);
        }

        if (returnBytes == 0) { return; }
        int statusBytes = stacksStatus ? 1 : 0;
        int physicalStack = CallFrame.OffsetAddress(stackBefore, -(returnBytes + statusBytes), ushort.MaxValue, wrapsPage);
        int retiredStack = before.Emulation ? 0x0100 | (physicalStack & 0xFF) : physicalStack;
        if (retiredStack != stackAfter) { return; }

        int slot = CallFrame.OffsetAddress(physicalStack, statusBytes + 1, ushort.MaxValue, wrapsPage);
        uint bank = (uint)before.ProgramBank << 16;
        ushort next = unchecked((ushort)(before.ProgramCounter + length));
        ushort saved = stacksStatus ? next : unchecked((ushort)(next - 1));
        uint stackedReturn = ReadReturn(slot, returnBytes, wrapsPage);
        if (stackedReturn != ((returnBytes == 3 ? bank : 0u) | saved)) { return; }

        uint destination = stacksStatus ? stackedReturn : bank | next;
        int? wrappedStackPointer = crossedEmulationPage && (wrapsPage || slot >> 8 == 1) ? stackAfter : null;
        Calls.Push(
            W65C816Frames.Of(before),
            destination,
            stack: 0,
            slot,
            interrupt,
            returnBytes,
            stackedReturn,
            wrapsPage,
            wrappedStackPointer,
            returnsLinearly: !stacksStatus);
    }

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame)
    {
        uint saved = frame.StackedReturn ?? throw new InvalidOperationException("No saved return address was recorded.");
        for (int offset = 0; offset < frame.ReturnBytes; offset++)
        {
            if (!frame.OwnsByte(offset)) { continue; }
            uint address = (uint)frame.AddressOf(offset, ushort.MaxValue);
            if (_peek(address) != unchecked((byte)(saved >> (offset * 8)))) { return false; }
        }

        return true;
    }

    private uint ReadReturn(int slot, int returnBytes, bool wrapsPage)
    {
        uint value = 0;
        for (int i = 0; i < returnBytes; i++)
        {
            uint address = (uint)CallFrame.OffsetAddress(slot, i, ushort.MaxValue, wrapsPage);
            value |= (uint)_peek(address) << (i * 8);
        }

        return value;
    }
}
