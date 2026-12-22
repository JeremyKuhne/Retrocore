// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks a TMS 9900's calls, which leave nothing on a stack: <c>BL</c>, <c>BLWP</c>, <c>XOP</c>, the interrupts and
///  LOAD.
/// </summary>
/// <remarks>
///  <para>
///   <c>BL</c> keeps its return address in R11 of the workspace it runs in, and the routine returns with
///   <c>B *R11</c> (<c>RT</c>). <c>BLWP</c>, <c>XOP</c>, an interrupt and LOAD switch to a new workspace and keep the
///   caller's WP, PC and ST in its R13, R14 and R15, and the routine returns with <c>RTWP</c>, which loads them back
///   (TMS 9900 data manual §3.5.4, §3.5.3 and §3.5.12, and §2.1-2.2 and §2.7 for the interrupt's and LOAD's
///   sequences).
///  </para>
///  <para>
///   With no stack pointer to watch, a frame ends by the instruction that returns from it, in the workspace it was
///   made for: the innermost frame of a workspace switch whose new workspace is the one <c>RTWP</c> leaves returned,
///   wherever R14 sent it, as a routine that skips its caller's inline data does; a <c>B</c> in a <c>BL</c>'s
///   workspace that lands on its return address, or up to <see cref="InlineData"/> bytes past it for a routine that
///   skips inline data, returned from the innermost such frame. Frames within one that returns, still tracked, were
///   abandoned and are lost. That is this model's reading: the data manual describes the instructions, not a
///   convention for leaving a routine. A routine that leaves by another instruction, or by <c>X</c> executing one of
///   these, ends no frame; a reset, a run that follows no calls, or more frames than are kept forgets them.
///  </para>
///  <para>
///   Nothing is on a stack, so no frame is ever suspended, and a frame's stack pointer is its workspace pointer.
///   The opcode and the return registers are read with the machine's side-effect-free peek, so only code it reaches
///   is followed, and only return addresses in workspaces it reaches are known: on the TI-99/4A, the console ROM,
///   the scratchpad and a cartridge's ROM.
///  </para>
/// </remarks>
internal sealed class Tms9900CallStack : IDebugCallStack
{
    /// <summary>
    ///  The bytes past a <c>BL</c>'s return address a <c>B</c> may land and still return from it, skipping inline data
    ///  as <c>BL</c> routines that read their arguments from the words after the call do.
    /// </summary>
    internal const int InlineData = 8;

    private const int ReturnRegister = 11 * 2;
    private const int ReturnCounterRegister = 14 * 2;

    private readonly List<Tms9900CallFrame> _frames = [];
    private readonly Func<ushort, byte> _peek;
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;

    /// <summary>
    ///  Creates the tracker over a machine's memory.
    /// </summary>
    /// <param name="peek">Reads a byte without side effects.</param>
    internal Tms9900CallStack(Func<ushort, byte> peek) => _peek = peek;

    /// <inheritdoc/>
    public ulong Next => _next;

    /// <inheritdoc/>
    public ulong? Innermost => _frames.Count == 0 ? null : _frames[^1].Identity;

    /// <summary>
    ///  Gets the frame of the processor's registers, as the debug target shows them.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame: PC, WP, ST and ST's flags byte, with WP as the stack pointer.</returns>
    internal static DebugFrame Of(in Tms9900Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = registers.ProgramCounter,
            StackPointer = registers.WorkspacePointer
        };

        frame[0] = registers.ProgramCounter;
        frame[1] = registers.WorkspacePointer;
        frame[2] = registers.Status;
        frame[3] = (uint)(registers.Status >> 8);
        return frame;
    }

    /// <summary>
    ///  Records what a step did: an instruction, or an interrupt's, LOAD's or RESET's sequence.
    /// </summary>
    /// <param name="before">The registers before the step.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="stop">How the step ended.</param>
    /// <param name="opcode">The instruction's first word, read before it ran; ignored for a sequence.</param>
    internal void Complete(in Tms9900Registers before, in Tms9900Registers after, StepStop stop, ushort opcode)
    {
        switch (stop)
        {
            case StepStop.ResetCompleted:
                Reset();
                return;
            case StepStop.InterruptEntered:
                // The response stored the interrupted PC in the new R14.
                Push(before, after.WorkspacePointer, ReturnCounterRegister, linked: false, interrupt: true);
                return;
            case not (StepStop.InstructionRetired or StepStop.Waiting):
                return;
        }

        switch (opcode)
        {
            case >= 0x0680 and <= 0x06BF:
                // BL: the return address is in R11.
                Push(before, before.WorkspacePointer, ReturnRegister, linked: true, interrupt: false);
                break;
            case (>= 0x0400 and <= 0x043F) or (>= 0x2C00 and <= 0x2FFF):
                // BLWP and XOP: the return address is in the new R14.
                Push(before, after.WorkspacePointer, ReturnCounterRegister, linked: false, interrupt: false);
                break;
            case >= 0x0440 and <= 0x047F:
                // B: a return from a BL made in this workspace.
                for (int i = _frames.Count - 1; i >= 0; i--)
                {
                    Tms9900CallFrame frame = _frames[i];
                    int past = (after.ProgramCounter - (int)frame.Return) & 0xFFFF;
                    if (frame.Linked && frame.Workspace == before.WorkspacePointer && past <= InlineData)
                    {
                        Return(i);
                        break;
                    }
                }

                break;
            case >= 0x0380 and <= 0x039F:
                // RTWP: a return from the workspace switch into this workspace.
                for (int i = _frames.Count - 1; i >= 0; i--)
                {
                    if (!_frames[i].Linked && _frames[i].Workspace == before.WorkspacePointer)
                    {
                        Return(i);
                        break;
                    }
                }

                break;
        }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        for (int i = _frames.Count - 1; i >= 0; i--) { End(i, FrameEnding.Lost); }
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        DebugFrame[] frames = new DebugFrame[_frames.Count + 1];
        frames[0] = current;
        for (int i = 0; i < _frames.Count; i++) { frames[i + 1] = _frames[_frames.Count - i - 1].Caller; }
        return frames;
    }

    /// <inheritdoc/>
    public bool IsSuspended(int index) => false;

    /// <inheritdoc/>
    public bool IsSuspended(int index, int stackPointer) => false;

    /// <inheritdoc/>
    public bool InInterrupt() => _frames.Exists(frame => frame.Interrupt);

    /// <inheritdoc/>
    public bool IsInterrupted(int index) => index >= 1 && index <= _frames.Count && _frames[^index].Interrupt;

    /// <inheritdoc/>
    public int Depth() => _frames.Count;

    /// <inheritdoc/>
    public (uint Address, int StackPointer)? ReturnTarget() =>
        _frames.Count == 0 ? null : (_frames[^1].Return, _frames[^1].Caller.StackPointer);

    /// <inheritdoc/>
    public bool TrackedSince(ulong identity) => _frames.Count > 0 && _frames[^1].Identity >= identity;

    /// <inheritdoc/>
    public void Watch(ulong identity)
    {
        _watched = identity;
        _ending = null;
    }

    /// <inheritdoc/>
    public FrameEnding? Ending(ulong identity)
    {
        if (_frames.Exists(frame => frame.Identity == identity)) { return null; }
        return identity == _watched ? _ending ?? FrameEnding.Lost : FrameEnding.Lost;
    }

    // A frame for the routine running in a workspace, returning where a register of it says. A BL's frame is linked,
    // returning by B; the others return by RTWP.
    private void Push(in Tms9900Registers caller, ushort workspace, int register, bool linked, bool interrupt)
    {
        if (_frames.Count == CallFrames.MaximumFrames) { End(0, FrameEnding.Lost); }
        ushort returnAddress = Word(workspace + register);
        _frames.Add(new(_next++, Of(caller), returnAddress, workspace, linked, interrupt));
    }

    // The frame at an index returned; the ones within it were abandoned.
    private void Return(int index)
    {
        for (int i = _frames.Count - 1; i > index; i--) { End(i, FrameEnding.Lost); }
        End(index, FrameEnding.Returned);
    }

    private void End(int index, FrameEnding ending)
    {
        if (_frames[index].Identity == _watched) { _ending = ending; }
        _frames.RemoveAt(index);
    }

    private ushort Word(int address) =>
        (ushort)((_peek((ushort)(address & 0xFFFE)) << 8) | _peek((ushort)((address & 0xFFFE) + 1)));
}
