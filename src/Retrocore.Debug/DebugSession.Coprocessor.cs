// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

// The machine's other processors, such as the Z80 SoftCard's or the Adam's 6801s: each its own thread beside the
// machine's CPU, from SoftCardThread up in the order of IDebugTarget.Processors.
//
// Where only the CPU that has the bus runs, as the SoftCard's Z80 and the Apple's 6502 do, the run checks
// breakpoints, steps and observes calls on that CPU's view, and a stop is that CPU's thread's. Each thread keeps its
// own frames, registers and disassembly; a coprocessor's memory references name its address space as a bank, such as
// z80:0x0100 or keyboard:0x0080.
internal sealed partial class DebugSession
{
    private const int SoftCardThread = 4;

    // The first coprocessor thread's frame ids start after this; the machine CPU's are 1 up to it.
    private const int SoftCardFrameBase = 1000;

    // The frame ids each coprocessor thread has, and so the most frames its stack trace shows: more than a call stack
    // holds (CallFrames.MaximumFrames), and few enough that six threads end below the Pascal thread's (PascalFrameBase).
    private const int CoprocessorFrames = 5000;

    // The thread of the last stop, whose top frame hides the macro levels the stop hides.
    private int _stoppedThread = 1;

    /// <summary>
    ///  Gets the view of the processor that has the bus: the SoftCard Z80's while it has it, else the machine's CPU.
    /// </summary>
    private IDebugTarget Cpu => _target?.ActiveProcessor is IDebugTarget active ? active : Target;

    // Whether a view is the machine's own CPU rather than a coprocessor.
    private bool IsMachineCpu(IDebugTarget view) => ReferenceEquals(view, _target);

    // The thread a CPU's view runs as.
    private int ThreadOf(IDebugTarget view)
    {
        if (IsMachineCpu(view) || _target is null) { return 1; }
        IReadOnlyList<IDebugProcessor> processors = _target.Processors;
        for (int index = 1; index < processors.Count; index++)
        {
            if (ReferenceEquals(processors[index], view)) { return SoftCardThread + index - 1; }
        }

        return SoftCardThread;
    }

    // The machine's second processor, such as the SoftCard's Z80, whose thread is SoftCardThread; null without one.
    private IDebugTarget? SecondProcessor => _target?.Processors is [_, IDebugTarget second, ..] ? second : null;

    // The machine's other processors' views, in thread order from SoftCardThread.
    private IEnumerable<IDebugTarget> Coprocessors => _target?.Processors.Skip(1).OfType<IDebugTarget>() ?? [];

    // Whether a thread is a coprocessor's that the machine has now.
    private bool IsCoprocessorThread(int thread) =>
        thread >= SoftCardThread && _target?.Processors is { } processors && thread - SoftCardThread + 1 < processors.Count;

    // The view a thread shows: a coprocessor's for its thread while it is installed, else the machine's CPU.
    private IDebugTarget ThreadTarget(int thread) =>
        IsCoprocessorThread(thread) && _target?.Processors[thread - SoftCardThread + 1] is IDebugTarget view
            ? view
            : Target;

    // The bank that names a thread's addresses in memory references: a coprocessor's own address space, none for the
    // machine's CPU.
    private DebugMemoryBank? ThreadBank(int thread) =>
        IsCoprocessorThread(thread) ? ThreadTarget(thread).Processor.Memory as DebugMemoryBank : null;

    // The frame ids of a thread's frames start after this.
    private static int FrameBase(int thread) =>
        thread >= SoftCardThread ? SoftCardFrameBase + (CoprocessorFrames * (thread - SoftCardThread)) : 0;

    // A frame id's thread and its index in that thread's frames. The coprocessors' frames run from SoftCardFrameBase
    // up to the Pascal thread's, CoprocessorFrames ids to a thread.
    private static (int Thread, int Index) FrameIndex(int frameId)
    {
        if (frameId <= SoftCardFrameBase || frameId >= PascalFrameBase) { return (1, frameId - 1); }
        int coprocessor = (frameId - SoftCardFrameBase - 1) / CoprocessorFrames;
        return (SoftCardThread + coprocessor, frameId - FrameBase(SoftCardThread + coprocessor) - 1);
    }

    // The view whose registers and memory a frame shows.
    private IDebugTarget FrameTarget(int frameId) => ThreadTarget(FrameIndex(frameId).Thread);
}
