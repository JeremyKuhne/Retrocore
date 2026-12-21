// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Hosting;

namespace Retrocore.Perf;

/// <summary>
///  Measures per-instruction <see cref="CallFrames.Moved"/> and <see cref="CallFrames.HasActiveInterrupt"/> cost across
///  1,000 non-stack CPU instructions with a 12-frame call stack (all active versus two suspended frames).
/// </summary>
[MemoryDiagnoser]
public class DebuggerHotPathBenchmarks
{
    private readonly byte[] _stack = new byte[0x100];
    private CallFrames? _activeFrames;
    private CallFrames? _suspendedFrames;
    private int _activeSp;
    private int _suspendedSp;

    /// <summary>
    ///  Builds two 12-frame 6502 call stacks: one with all frames active and one with the innermost two frames
    ///  suspended above S.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _activeFrames = new(pageStack: true, pointsAtLastByte: false, intact: Intact);
        _suspendedFrames = new(pageStack: true, pointsAtLastByte: false, intact: Intact);

        int sp = 0xFF;
        for (int index = 0; index < 12; index++)
        {
            ushort returnAddress = (ushort)(0x4000 + (index * 8));
            int slot = sp - 1;
            _stack[slot] = (byte)returnAddress;
            _stack[slot + 1] = (byte)(returnAddress >> 8);
            _activeFrames.Push(caller: default, returnAddress, stack: 0, slot, interrupt: index == 4);
            _suspendedFrames.Push(caller: default, returnAddress, stack: 0, slot, interrupt: index == 4);
            sp -= 2;
        }

        _activeSp = sp;
        _activeFrames.Moved(_activeSp, _activeSp, stack: 0, load: false);

        _suspendedSp = sp + 4;
        _suspendedFrames.Loaded(sp, _suspendedSp, stack: 0, accessiblePage: null);
    }

    /// <summary>
    ///  Verifies both 12-frame stacks stayed intact throughout the benchmark run.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (_activeFrames?.All.Count != 12 || _suspendedFrames?.All.Count != 12)
        {
            throw new InvalidOperationException("Call-frame depth changed unexpectedly during benchmark execution.");
        }
    }

    /// <summary>
    ///  Steps 1,000 non-stack instructions while all 12 frames are active on the stack.
    /// </summary>
    /// <returns>Whether an active interrupt frame is present.</returns>
    [Benchmark(Baseline = true)]
    public bool ActiveCallStack1000Instructions()
    {
        CallFrames frames = _activeFrames ?? throw new InvalidOperationException("Benchmark setup was not run.");
        bool inInterrupt = false;
        for (int step = 0; step < 1000; step++)
        {
            frames.Moved(_activeSp, _activeSp, stack: 0, load: false);
            inInterrupt ^= frames.HasActiveInterrupt(_activeSp, stack: 0);
        }

        return inInterrupt;
    }

    /// <summary>
    ///  Steps 1,000 non-stack instructions while two innermost frames are suspended and checked by reference.
    /// </summary>
    /// <returns>Whether an active interrupt frame is present.</returns>
    [Benchmark]
    public bool SuspendedCallStack1000Instructions()
    {
        CallFrames frames = _suspendedFrames ?? throw new InvalidOperationException("Benchmark setup was not run.");
        bool inInterrupt = false;
        for (int step = 0; step < 1000; step++)
        {
            frames.Moved(_suspendedSp, _suspendedSp, stack: 0, load: false);
            inInterrupt ^= frames.HasActiveInterrupt(_suspendedSp, stack: 0);
        }

        return inInterrupt;
    }

    private bool Intact(in CallFrame frame)
    {
        ushort stored = (ushort)(_stack[frame.Slot] | (_stack[frame.Slot + 1] << 8));
        return stored == frame.Return;
    }
}
