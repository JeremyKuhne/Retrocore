// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Regression and zero-allocation checks for per-instruction debugger hot paths: call-frame pruning, BASIC runtime
///  memory views, breakpoint bitset clearing, exception-filter bitmasks, and bank memory freezes.
/// </summary>
[TestClass]
public sealed class DebuggerHotPathTests
{
    /// <summary>
    ///  <see cref="CallFrames.Moved"/> skips <c>Prune</c> stack scans and <see cref="FrameIntact"/> checks across
    ///  active non-stack instructions with zero allocations, re-enables per-instruction checking as soon as any frame
    ///  is suspended, loses an overwritten suspended frame on the exact instruction that corrupted it, and resumes the
    ///  fast path once no suspended frames remain.
    /// </summary>
    [TestMethod]
    public void CallFramesPruneSkipsActiveFramesAndDetectsSuspendedOverwriteOnExactInstruction()
    {
        byte[] stack = new byte[0x100];
        int intactChecks = 0;

        bool Intact(in CallFrame frame)
        {
            intactChecks++;
            ushort stored = (ushort)(stack[frame.Slot] | (stack[frame.Slot + 1] << 8));
            return stored == frame.Return;
        }

        CallFrames frames = new(pageStack: true, pointsAtLastByte: false, intact: Intact);
        int sp = 0xFF;
        ulong[] identities = new ulong[6];
        for (int index = 0; index < identities.Length; index++)
        {
            ushort returnAddress = (ushort)(0x2000 + (index * 0x10));
            int slot = sp - 1;
            stack[slot] = (byte)returnAddress;
            stack[slot + 1] = (byte)(returnAddress >> 8);
            identities[index] = frames.Next;
            frames.Push(caller: default, returnAddress, stack: 0, slot, interrupt: index == 2);
            sp -= 2;
        }

        // First Prune establishes that zero frames are suspended at sp.
        frames.Moved(sp, sp, stack: 0, load: false);
        intactChecks.Should().Be(0, "active frames do not invoke FrameIntact");
        frames.HasActiveInterrupt(sp, stack: 0).Should().BeTrue();

        void StepNonStackInstructions()
        {
            for (int step = 0; step < 32; step++)
            {
                frames.Moved(sp, sp, stack: 0, load: false);
                _ = frames.HasActiveInterrupt(sp, stack: 0);
            }
        }

        StepNonStackInstructions();
        intactChecks = 0;
        Allocations.During(StepNonStackInstructions).Should().Be(0);
        intactChecks.Should().Be(0);

        // Suspend the innermost two frames (indices 4 and 5) by loading S four bytes higher.
        int suspendedSp = sp + 4;
        frames.Loaded(sp, suspendedSp, stack: 0, accessiblePage: null);
        frames.All.Should().HaveCount(6);
        frames.Watch(identities[5]);

        int beforeStep = intactChecks;
        frames.Moved(suspendedSp, suspendedSp, stack: 0, load: false);
        (intactChecks - beforeStep).Should().Be(2, "both suspended frames must be checked on every instruction");
        frames.Ending(identities[5]).Should().BeNull();

        // Overwrite the innermost suspended frame's return address on a non-stack store instruction.
        int innermostSlot = frames.All[^1].Slot;
        stack[innermostSlot] ^= 0xFF;
        frames.Moved(suspendedSp, suspendedSp, stack: 0, load: false);
        frames.Ending(identities[5]).Should().Be(FrameEnding.Lost);
        frames.All.Should().HaveCount(5);

        // Corrupt the remaining suspended frame (index 4) so zero suspended frames remain, then verify fast-path resumes.
        frames.Watch(identities[4]);
        int fourthSlot = frames.All[^1].Slot;
        stack[fourthSlot] ^= 0xFF;
        frames.Moved(suspendedSp, suspendedSp, stack: 0, load: false);
        frames.Ending(identities[4]).Should().Be(FrameEnding.Lost);
        frames.All.Should().HaveCount(4);

        intactChecks = 0;
        frames.Moved(suspendedSp, suspendedSp, stack: 0, load: false);
        intactChecks.Should().Be(0, "fast path resumes once no suspended frames remain");

        // Switching to another stack suspends the 4 frames on stack 0 and must bypass the cached stack-0 fast path.
        frames.Moved(suspendedSp, suspendedSp, stack: 1, load: false);
        intactChecks.Should().Be(4, "a stack switch suspends frames on the other stack and checks them");
    }

    /// <summary>
    ///  <see cref="DebugTargetBase.BasicMemory"/> is reused across <see cref="IDebugTarget.Runtimes"/> and
    ///  <see cref="DebugTargetBase.BasicInDirectMode"/> without per-call heap allocations, and direct bus peeks plus
    ///  <see cref="IDebugCallStack.InInterrupt"/> allocate nothing.
    /// </summary>
    [TestMethod]
    public void BasicInDirectModeReusesTargetBasicMemoryWithZeroAllocations()
    {
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(new JsonObject { ["sound"] = "off" });
        IBasicRuntime basic = target.Runtimes.OfType<IBasicRuntime>().Single();
        basic.Memory.Should().BeSameAs(target.BasicMemory);

        void ProbeTarget()
        {
            _ = target.BasicInDirectMode;
            _ = basic.InDirectMode;
            _ = target.Peek(0xFFFC);
            _ = target.CallStack.InInterrupt();
        }

        ProbeTarget();
        Allocations.During(ProbeTarget).Should().Be(0);
    }

    /// <summary>
    ///  Pre-launch BASIC requests still report that no machine has been launched, instruction breakpoints clear cleanly
    ///  without leaving stale entries, exception-filter updates both enable and disable <c>BRK</c> stops, and bank
    ///  memory freezes hold auxiliary RAM bytes across writes.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void DapBreakpointsExceptionFiltersAndBankFreezesPreserveContracts()
    {
        // Program at $0300:
        //   $0300: NOP ($EA)
        //   $0301: STA $C005 (RAMWRTON -> writes go to auxiliary RAM)
        //   $0304: LDA #$99
        //   $0306: STA $0400
        //   $0309: STA $C004 (RAMWRTOFF -> back to main RAM)
        //   $030C: BRK ($00)
        byte[] program = [0xEA, 0x8D, 0x05, 0xC0, 0xA9, 0x99, 0x8D, 0x00, 0x04, 0x8D, 0x04, 0xC0, 0x00];
        string tempFile = Path.Join(Path.GetTempPath(), $"retrocore_dbg_perf_{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(tempFile, program);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Fails("retro/basic/program", []).Should().Contain("No machine has been launched.");

            client.Request("launch", new()
            {
                ["machine"] = "apple2e",
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["program"] = tempFile,
                ["loadAddress"] = 0x0300,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true,
                ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            // Freeze aux:$0400 at $5A.
            client.Request("retro/memory/freeze", new()
            {
                ["memoryReference"] = "aux:0x0400",
                ["freeze"] = new JsonArray(new JsonObject
                {
                    ["offset"] = 0,
                    ["value"] = 0x5A
                })
            });

            // Set an instruction breakpoint at $0301, hit it, then clear all instruction breakpoints.
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = "0x0301"
                })
            });

            client.Request("continue", new()
            {
                ["threadId"] = 1
            });

            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");

            // Disable BRK filter first: from $0301 (not a reported BRK stop), $030C's BRK must enter the IRQ vector
            // rather than stopping as an exception.
            byte[] irqVectorBytes = Convert.FromBase64String(client.Request("readMemory", new()
            {
                ["memoryReference"] = "0xFFFE",
                ["count"] = 2
            }).String("data") ?? "");

            int irqHandler = irqVectorBytes[0] | (irqVectorBytes[1] << 8);
            client.Request("setExceptionBreakpoints", new()
            {
                ["filters"] = new JsonArray()
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"0x{irqHandler:X4}"
                })
            });

            client.Request("continue", new()
            {
                ["threadId"] = 1
            });

            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");

            byte[] auxByte = Convert.FromBase64String(client.Request("readMemory", new()
            {
                ["memoryReference"] = "aux:0x0400",
                ["count"] = 1
            }).String("data") ?? "");

            auxByte.Should().Equal(0x5A);

            // Re-enable the BRK filter, clear instruction breakpoints, and relaunch: now $030C's BRK must stop as an exception.
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray()
            });

            client.Request("setExceptionBreakpoints", new()
            {
                ["filters"] = new JsonArray("brk")
            });

            client.Request("launch", new()
            {
                ["machine"] = "apple2e",
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["program"] = tempFile,
                ["loadAddress"] = 0x0300,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = false,
                ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("exception");
        }
        finally
        {
            File.Delete(tempFile);
        }
    }
}
