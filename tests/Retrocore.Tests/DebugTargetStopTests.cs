// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  How the debug targets end a run: only a CPU that has stopped ends one, as a 6502 does at STP or an NMOS JAM; a CPU
///  waiting for something outside it, as a halted Z80 or a 65C02 in WAI does, idles, and the run goes on.
/// </summary>
[TestClass]
public class DebugTargetStopTests
{
    /// <summary>
    ///  A Z80 that runs HALT waits there, idle, through traced and untraced cycles, without ending either.
    /// </summary>
    [TestMethod]
    public void HaltedZ80Idles()
    {
        byte[] system = new byte[0x3000];
        system[0] = 0x76;
        Trs80Machine machine = new(new Trs80Configuration(), new Trs80Roms(system, new byte[Trs80Roms.CharacterGeneratorSize]));
        IDebugTarget target = new Trs80DebugTarget(machine, revision: null);

        target.IsIdle.Should().BeFalse();
        for (int cycle = 0; cycle < 1000; cycle++) { target.StepCycle(); }
        target.IsIdle.Should().BeTrue("HALT waits for an interrupt");
        target.ProgramCounter.Should().Be(1, "a halted Z80 is at the instruction after its HALT");

        target.RunCycles(10_000);
        target.IsIdle.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeTrue();
    }

    /// <summary>
    ///  Step out stops at a stack switch instead of searching for a caller on the abandoned stack.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="breakpoint">Whether a breakpoint is at the stack switch's successor.</param>
    [TestMethod]
    [DataRow("apple2", false)]
    [DataRow("apple2", true)]
    [DataRow("coco", false)]
    [DataRow("coco", true)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [Timeout(30000)]
    public void SteppingOutStopsWhenTheStackIsReplaced(string machine, bool breakpoint)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            bool coco = machine == "coco";
            int address = apple || coco ? 0x0200 : 0x8000;
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00, 0x00];

            byte[] routine = apple
                ? [0xA2, 0xE0, 0x9A, 0x60]
                : coco ? [0x10, 0xCE, 0x04, 0x00, 0x39] : [0x31, 0x00, 0x91, 0xC9];

            int stack = apple ? 0x01E1 : coco ? 0x0400 : 0x9100;
            byte[] returnAddress = apple ? [0x05, 0x02] : coco ? [0x02, 0x07] : [0x06, 0x80];
            int switchEnd = address + 0x10 + (apple ? 3 : coco ? 4 : 3);
            int later = address + (coco ? 8 : 7);
            byte[] code = new byte[0x15];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = $"0x{stack:X4}", ["data"] = Convert.ToBase64String(returnAddress)
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"0x{(breakpoint ? switchEnd : later):X4}"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(breakpoint ? "instruction breakpoint" : "step");
            if (!breakpoint) { stop.String("description").Should().Contain("call stack"); }
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be($"0x{switchEnd:X4}");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Reloading the current stack pointer keeps the caller and lets step out return normally.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="fromRegister">Whether to load the Z80 or 8080 stack pointer from HL.</param>
    [TestMethod]
    [DataRow("coco", false)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [Timeout(30000)]
    public void SteppingOutKeepsTheCallerWhenTheStackPointerIsUnchanged(string machine, bool fromRegister)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool coco = machine == "coco";
            int address = coco ? 0x0200 : 0x8000;
            byte[] setup = coco
                ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]
                : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];

            byte[] routine = coco
                ? [0x10, 0xCE, 0x03, 0xFD, 0x39]
                : fromRegister ? [0x21, 0xFE, 0x8F, 0xF9, 0xC9] : [0x31, 0xFE, 0x8F, 0xC9];

            byte[] code = new byte[0x15];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(coco ? "0x0207" : "0x8006");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Step out follows a rewritten return address, rather than stopping when the stack's saved word changes.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingOutFollowsARewrittenReturn()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x16];
            byte[] start = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0x12];
            start.CopyTo(code, 0); // LDS #$03FF; JSR $0210; NOPs
            byte[] routine = [0xC6, 0x08, 0xF7, 0x03, 0xFE, 0x39]; // LDB #$08; STB $03FE; RTS
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0208");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping a 6809 SYNC stops when it waits, without hitting the following instruction's breakpoint. Step out
    ///  stops in a waiting subroutine as well, even though its caller has not resumed.
    /// </summary>
    /// <param name="command">The instruction step request.</param>
    /// <param name="outOf">Whether the wait is in a subroutine.</param>
    [TestMethod]
    [DataRow("stepIn", false)]
    [DataRow("next", false)]
    [DataRow("stepOut", true)]
    [Timeout(30000)]
    public void SteppingWaitingSixtyEightOhNineStops(string command, bool outOf)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = outOf ? new byte[0x12] : [0x13, 0x12]; // SYNC; NOP
            if (outOf)
            {
                byte[] setup = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10]; // LDS #$03FF; JSR $0210
                setup.CopyTo(code, 0);
                code[0x10] = 0x13; // SYNC
                code[0x11] = 0x39; // RTS
            }

            File.WriteAllBytes(program, code);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = outOf ? "0x0211" : "0x0201"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            if (outOf)
            {
                for (int step = 0; step < 2; step++)
                {
                    client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                    client.Event("stopped").String("reason").Should().Be("step");
                }
            }

            for (int step = 0; step < 2; step++)
            {
                client.Request(command, new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
                client.Request("evaluate", new() { ["expression"] = "PC" })
                    .String("memoryReference").Should().Be(outOf ? "0x0211" : "0x0201");
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Repeated wait steps keep the caller, even when the next instruction would replace the stack.
    /// </summary>
    /// <param name="machine">The waiting 6809 or Z80 target.</param>
    [TestMethod]
    [DataRow("coco")]
    [DataRow("trs80-model1")]
    [DataRow("softcard")]
    [Timeout(30000)]
    public void RepeatedWaitStepsKeepTheCaller(string machine)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool coco = machine == "coco";
            bool softCard = machine == "softcard";
            int address = coco ? 0x0200 : softCard ? 0xFE00 : 0x8000;
            byte[] code = coco
                ?
                [
                    0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0, 0, 0, 0, 0, 0, 0, 0,
                    0x13, 0x10, 0xCE, 0x04, 0x00, 0x39 // SYNC; LDS #$0400; RTS
                ]
                : softCard
                    ?
                    [
                        0x31, 0x00, 0xFD, 0xCD, 0x10, 0xFE, 0x00, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                        0x76, 0x31, 0x00, 0xFC, 0xC9 // HALT; LD SP,$FC00; RET
                    ]
                    :
                    [
                        0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                        0x76, 0x31, 0x00, 0x91, 0xC9 // HALT; LD SP,$9100; RET
                    ];

            if (softCard) { File.WriteAllText(program, ".cpu Z80\n.org $FE00\nhalt\n"); }
            else { File.WriteAllBytes(program, code); }

            JsonObject launch = new()
            {
                ["machine"] = softCard ? "apple2" : machine,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (softCard)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
                launch["softCard"] = 4;
                launch["source"] = program;
            }
            else { launch["program"] = program; }

            int thread = softCard ? 4 : 1;
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            if (softCard)
            {
                client.Request("writeMemory", new()
                {
                    ["memoryReference"] = "z80:0xFE00", ["data"] = Convert.ToBase64String(code)
                });
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = thread }).Int("totalFrames").Should().Be(2);
            client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("stackTrace", new() { ["threadId"] = thread }).Int("totalFrames").Should().Be(2);

            client.Request("stepOut", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("stackTrace", new() { ["threadId"] = thread }).Int("totalFrames").Should().Be(2);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A masked interrupt that wakes SYNC leaves the next instruction's breakpoint to be checked before its fetch.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void MaskedInterruptWakingSyncMeetsTheNextBreakpoint()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0x1A, 0x50, 0x86, 0x05, 0xB7, 0xFF, 0x01, 0x13, // Mask IRQ; enable horizontal IRQ; SYNC.
                0x86, 0x42, 0xB7, 0x03, 0x00, 0x20, 0xFE        // LDA #$42; STA $0300; loop.
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0])
            });

            JsonObject set = client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["instructionReference"] = "0x0208" },
                    new JsonObject { ["instructionReference"] = "0x020D" })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            (set["breakpoints"]?[1]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 4; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0208");

            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0]), "the following store has not run");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  An IRQ waking SYNC or CWAI records its own frame without treating the following LDS as executed.
    /// </summary>
    /// <param name="cwai">Whether the wait has already stacked its interrupt frame.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void InterruptWakingSixtyEightOhNineKeepsTheCaller(bool cwai)
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-cwai-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            byte[] rom = new byte[0x2000];
            byte[] handler = [0xB6, 0xFF, 0x00, 0x3B]; // LDA $FF00; RTI
            handler.CopyTo(rom, 0);
            rom[0x1FF8] = 0xA0;
            rom[0x1FF9] = 0x00;
            File.WriteAllBytes(Path.Join(folder, "bas12.rom"), rom);
            string program = Path.Join(folder, "program.bin");
            byte[] code = new byte[0x37];
            byte[] setup =
            [
                0x10, 0xCE, 0x03, 0xFF,       // LDS #$03FF
                0x1C, 0xEF,                   // Unmask IRQ.
                0x86, 0x05, 0xB7, 0xFF, 0x01, // Enable horizontal IRQ.
                0xBD, 0x02, 0x20, 0x12        // JSR $0220; NOP
            ];

            byte[] routine = cwai
                ? [0x3C, 0xEF, 0x10, 0xCE, 0x04, 0x00, 0x39] // CWAI #$EF; LDS #$0400; RTS
                : [0x13, 0x10, 0xCE, 0x04, 0x00, 0x39];      // SYNC; LDS #$0400; RTS

            setup.CopyTo(code, 0);
            byte[] nested = [0xBD, 0x02, 0x30, 0x39]; // JSR $0230; RTS
            nested.CopyTo(code, 0x20);
            routine.CopyTo(code, 0x30);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["romDirectory"] = folder,
                ["extendedBasic"] = "none",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            string vector = client.Request("readMemory", new() { ["memoryReference"] = "0xFFF8", ["count"] = 2 })
                .String("data") ?? throw new AssertFailedException("No IRQ vector was read.");

            byte[] bytes = Convert.FromBase64String(vector);
            string handlerAddress = $"0x{(bytes[0] << 8 | bytes[1]):X4}";
            JsonObject set = client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = handlerAddress })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 7; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3);
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(handlerAddress);

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(4);
            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(cwai ? "0x0232" : "0x0231");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A disk controller's temporary HALT does not end a step over or out of a 6809 subroutine.
    /// </summary>
    /// <param name="outOf">Whether the step starts inside the subroutine.</param>
    /// <param name="watch">Whether a data breakpoint stops on the write that starts the hold.</param>
    /// <param name="longSeek">Whether the controller seeks for more than a million CPU cycles.</param>
    /// <param name="breakAfterHold">Whether to stop at the first instruction after the hold.</param>
    [TestMethod]
    [DataRow(false, false, false, false)]
    [DataRow(true, false, false, false)]
    [DataRow(false, true, false, false)]
    [DataRow(true, true, false, false)]
    [DataRow(false, false, true, false)]
    [DataRow(false, false, false, true)]
    [Timeout(30000)]
    public void SteppingThroughCocoDiskHoldReturnsToTheCaller(bool outOf, bool watch, bool longSeek, bool breakAfterHold)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x28];
            byte[] setup = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]; // LDS #$03FF; JSR $0210; NOP
            byte[] routine = longSeek
                ?
                [
                    0x86, 0x09, 0xB7, 0xFF, 0x40, // Select drive 0 and start its motor.
                    0x86, 0x27, 0xB7, 0xFF, 0x4B, // Seek to track 39.
                    0x86, 0x13, 0xB7, 0xFF, 0x48, // Seek at 30 ms per track.
                    0x86, 0x89, 0xB7, 0xFF, 0x40, // Enable HALT until the controller interrupts.
                    0x12, 0x39                    // NOP; RTS
                ]
                :
                [
                    0x86, 0x09, 0xB7, 0xFF, 0x40,
                    0x86, 0x50, 0xB7, 0xFF, 0x48, // Step the drive, completing after 6 ms.
                    0x86, 0x89, 0xB7, 0xFF, 0x40,
                    0x12, 0x39
                ];

            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["diskController"] = true,
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            if (watch)
            {
                JsonObject set = client.Request("setDataBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["dataId"] = "mem:FF40:1", ["accessType"] = "write", ["hitCondition"] = "2"
                    })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            }

            if (breakAfterHold)
            {
                JsonObject set = client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0220" })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            if (outOf)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request(outOf ? "stepOut" : "next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be(
                watch ? "data breakpoint" : breakAfterHold ? "instruction breakpoint" : "step");

            if (watch || breakAfterHold)
            {
                client.Request("evaluate", new() { ["expression"] = "PC" })
                    .String("memoryReference").Should().Be(watch ? "0x021F" : "0x0220");

                client.Request(watch ? "setDataBreakpoints" : "setInstructionBreakpoints",
                    new() { ["breakpoints"] = new JsonArray() });

                client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0207", "the disk hold clears before the subroutine returns");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A step started during a disk hold runs the pending instruction after the controller releases the CPU.
    /// </summary>
    /// <param name="breakAfterHold">Whether a breakpoint stops at the instruction before it executes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingFromCocoDiskHoldExecutesThePendingInstruction(bool breakAfterHold)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0x86, 0x09, 0xB7, 0xFF, 0x40, // Select drive 0 and start its motor.
                0x86, 0x50, 0xB7, 0xFF, 0x48, // Step the drive.
                0x86, 0x89, 0xB7, 0xFF, 0x40, // Hold the CPU until the controller interrupts.
                0x12, 0x86, 0x77              // NOP; LDA #$77
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["diskController"] = true,
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            if (breakAfterHold)
            {
                client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0210" })
                });
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("retro/runUntil", new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = 0x5000 },
                ["maxCycles"] = 1000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("cycleBudgetExceeded");
            client.Event("stopped").String("reason").Should().Be("pause");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            if (breakAfterHold)
            {
                client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
                client.Request("evaluate", new() { ["expression"] = "PC" })
                    .String("memoryReference").Should().Be("0x0210");

                client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            }

            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0212");

            client.Request("evaluate", new() { ["expression"] = "A" })
                .String("result").Should().StartWith("$77");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A device that never releases HALT pauses a step with an explanation rather than blocking indefinitely.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void IndefiniteCocoDiskHoldPausesTheStep()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0, 0, 0, 0, 0, 0, 0, 0,
                0x86, 0x89, 0xB7, 0xFF, 0x40, 0x12, 0x39
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["diskController"] = true,
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("pause");
            stop.String("description").Should().Contain("held by a device");
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping a halted Z80 finishes its refresh cycle, so continuing passes a breakpoint set at its idle PC.
    /// </summary>
    /// <param name="softCard">Whether the Z80 is an Apple II SoftCard.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingHaltedZ80KeepsItsBreakpointBoundary(bool softCard)
    {
        string program = Path.GetTempFileName();
        try
        {
            int address = softCard ? 0xFE00 : 0x8000;
            File.WriteAllText(program, $".cpu Z80\n.org ${address:X4}\nhalt\nnop\n");
            JsonObject launch = new()
            {
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["source"] = program,
                ["loadAddress"] = address,
                ["stopOnEntry"] = true
            };

            if (softCard)
            {
                launch["machine"] = "apple2";
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
                launch["softCard"] = 4;
            }
            else
            {
                launch["machine"] = "trs80-model1";
                launch["bootSeconds"] = 0;
            }

            int thread = softCard ? 4 : 1;
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"{(softCard ? "z80:" : "")}0x{address + 1:X4}"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
                if (softCard && step == 0)
                {
                    client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                    JsonObject stop = client.Event("stopped");
                    stop.String("reason").Should().Be("pause");
                    stop.String("description").Should().Contain("held by a device");
                    stop.Int("threadId").Should().Be(1, "the Apple remains held while the Z80 waits for an interrupt");
                }
            }

            client.Request("retro/runUntil", new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = 0x5000 },
                ["maxCycles"] = 1000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("cycleBudgetExceeded",
                "HALT refreshes without executing the instruction after it");

            client.Event("stopped").String("reason").Should().Be("pause");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A host instruction that gives the Z80 the bus still finishes and reports its own watchpoint.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    /// <param name="watch">Whether the switch has a conditional watchpoint.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void AppleStepFinishesTheInstructionThatGivesTheBusAway(bool apple3, bool watch)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, apple3
                ? [0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xEE, 0xFC, 0xFF, 0xA9, 0x5A, 0xEA]
                : [0xA9, 0x10, 0xEE, 0x00, 0xC4, 0xA9, 0x5A, 0xEA]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String([0x00, 0x76])
            });

            if (watch)
            {
                JsonObject set = client.Request("setDataBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["dataId"] = apple3 ? "mem:FFFC:1" : "mem:C400:1",
                        ["accessType"] = apple3 ? "read" : "write",
                        ["condition"] = "A == $10"
                    })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            int steps = apple3 ? 3 : 2;
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                JsonObject stop = client.Event("stopped");
                stop.String("reason").Should().Be(watch && step == steps - 1 ? "data breakpoint" : "step");
                stop.Int("threadId").Should().Be(1);
            }

            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
                .Should().Be(apple3 ? "0x0208" : "0x0205");

            client.Request("evaluate", new() { ["expression"] = "A" })
                .String("result").Should().StartWith("$10");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A watchpoint on an interrupted host instruction stops at its completion even after the Z80 takes the bus.
    /// </summary>
    /// <param name="beforePause">Whether the watch was installed before the mid-instruction pause.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void InterruptedAppleHandoffReportsItsWatchpoint(bool beforePause)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xA9, 0x10, 0xEE, 0x00, 0xC4, 0xA9, 0x5A, 0xEA, 0x4C, 0x07, 0x02]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String([0x00, 0x76])
            });

            void SetWatch()
            {
                JsonObject set = client.Request("setDataBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["dataId"] = "mem:C400:1", ["accessType"] = "write", ["condition"] = "A == $10"
                    })
                });

                set["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            }

            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "scanline 0:14" })
            });

            if (beforePause) { SetWatch(); }
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("function breakpoint");
            if (!beforePause) { SetWatch(); }
            client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.Int("threadId").Should().Be(1);
            stop["hitBreakpointIds"]?.AsArray().Should().ContainSingle();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x0205");
            client.Request("evaluate", new() { ["expression"] = "A" }).String("result").Should().StartWith("$10");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0207" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("instruction breakpoint", "the host write is not watched a second time");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x0207");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A Z80 watchpoint evaluates at its instruction's boundary, even when the host resumes before that boundary.
    ///  Updating the watches retains an enabled pending hit but discards a removed or invalid one.
    /// </summary>
    /// <param name="thread">The CPU stepped after the host breakpoint.</param>
    /// <param name="update">How the data breakpoints change while stopped.</param>
    [TestMethod]
    [DataRow(1, "none")]
    [DataRow(4, "none")]
    [DataRow(1, "add")]
    [DataRow(4, "add")]
    [DataRow(1, "remove")]
    [DataRow(1, "invalid")]
    [DataRow(1, "condition")]
    [Timeout(30000)]
    public void SoftCardWatchWaitsForInstructionCompletion(int thread, string update)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEA, 0x4C, 0x05, 0x02]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x21, 0x00, 0x20, 0x11, 0x00, 0xE4, 0x01, 0x01, 0x00, 0x3E, 0xFF, 0xED, 0xA0, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x2000", ["data"] = Convert.ToBase64String([0x42])
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            for (int step = 0; step < 4; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
                JsonObject setup = client.Event("stopped");
                setup.String("reason").Should().Be("step");
                setup.Int("threadId").Should().Be(4);
            }

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:E400:1", ["accessType"] = "write", ["condition"] = "BC == $0000"
                })
            });

            watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No watchpoint ID.");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0205" })
            });

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject hostStop = client.Event("stopped");
            hostStop.String("reason").Should().Be("instruction breakpoint");
            hostStop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 1001 })
                .String("result").Should().StartWith("$1");

            if (update != "none")
            {
                JsonArray breakpoints = [];
                if (update != "remove")
                {
                    breakpoints.Add(new JsonObject
                    {
                        ["dataId"] = "bank:z80:E400:1",
                        ["accessType"] = "write",
                        ["condition"] = update == "condition" ? "BC == $0001" : "BC == $0000",
                        ["hitCondition"] = update == "invalid" ? "invalid" : null
                    });
                }

                breakpoints.Add(new JsonObject { ["dataId"] = "mem:0300:1", ["accessType"] = "write" });
                JsonObject changed = client.Request("setDataBreakpoints", new() { ["breakpoints"] = breakpoints });
                if (update != "remove")
                {
                    changed["breakpoints"]?[0]?["id"]?.GetValue<int>().Should().Be(watchId);
                    changed["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().Be(update != "invalid");
                }
            }

            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
            JsonObject dataStop = client.Event("stopped");
            if (update is "remove" or "invalid" or "condition")
            {
                dataStop.String("reason").Should().Be("step");
                dataStop.Int("threadId").Should().Be(thread);
            }
            else
            {
                dataStop.String("reason").Should().Be("data breakpoint");
                dataStop.Int("threadId").Should().Be(4);
                dataStop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().ContainSingle().Which
                    .Should().Be(watchId);
            }

            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 1001 })
                .String("result").Should().StartWith("$0");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  An interrupted host watch survives changes to other watches, but not removal, invalidation, a malformed update
    ///  that removes it, or a CPU reset. A reset's own vector reads are still watched.
    /// </summary>
    /// <param name="action">The action taken while the instruction is interrupted.</param>
    [TestMethod]
    [DataRow("add")]
    [DataRow("remove")]
    [DataRow("invalid")]
    [DataRow("condition")]
    [DataRow("malformed")]
    [DataRow("reset")]
    [DataRow("resetVector")]
    [Timeout(30000)]
    public void InterruptedHostWatchFollowsUpdatesAndReset(string action)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xAD, 0x00, 0x03, 0xEA]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0x5A])
            });

            JsonArray initial = [new JsonObject { ["dataId"] = "mem:0201:1", ["accessType"] = "read" }];
            if (action == "resetVector")
            {
                initial.Add(new JsonObject { ["dataId"] = "mem:FFFC:1", ["accessType"] = "read" });
            }

            JsonObject watch = client.Request("setDataBreakpoints", new() { ["breakpoints"] = initial });
            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No host watchpoint ID.");

            int? vectorId = action == "resetVector" ? watch["breakpoints"]?[1]?["id"]?.GetValue<int>() : null;
            client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("machineReset") });
            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "scanline 0:9" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("function breakpoint");
            client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray() });

            if (action is "reset" or "resetVector")
            {
                client.Request("retro/reset", []);
            }
            else
            {
                JsonArray changed = [];
                if (action is not ("remove" or "malformed"))
                {
                    changed.Add(new JsonObject
                    {
                        ["dataId"] = "mem:0201:1",
                        ["accessType"] = "read",
                        ["condition"] = action == "condition" ? "A == $FF" : null,
                        ["hitCondition"] = action == "invalid" ? "invalid" : null
                    });
                }

                if (action == "malformed")
                {
                    changed.Add(new JsonObject());
                    JsonObject request = new() { ["breakpoints"] = changed };
                    client.Fails("setDataBreakpoints", request).Should().Contain("dataId is required");
                }
                else
                {
                    changed.Add(new JsonObject { ["dataId"] = "mem:0400:1", ["accessType"] = "read" });
                    JsonObject result = client.Request("setDataBreakpoints", new() { ["breakpoints"] = changed });
                    if (action != "remove")
                    {
                        result["breakpoints"]?[0]?["id"]?.GetValue<int>().Should().Be(watchId);
                        result["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().Be(action != "invalid");
                    }
                }

                client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0203" })
                });
            }

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            if (action == "reset")
            {
                stop.String("reason").Should().Be("breakpoint");
                stop.String("description").Should().Be("The machine reset.");
            }
            else if (action is "add" or "resetVector")
            {
                stop.String("reason").Should().Be("data breakpoint");
                stop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().ContainSingle().Which
                    .Should().Be(action == "add" ? watchId : vectorId);
            }
            else
            {
                stop.String("reason").Should().Be("instruction breakpoint");
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  On the Model I and III, reset is an NMI: an interrupted instruction and its watch finish before the handler.
    /// </summary>
    /// <param name="machine">The TRS-80 model.</param>
    [TestMethod]
    [DataRow("trs80-model1")]
    [DataRow("trs80-model3")]
    [Timeout(30000)]
    public void NmiResetKeepsAnInterruptedWatch(string machine)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0x21, 0x00, 0x81, 0x34, 0x00]); // LD HL,$8100; INC (HL); NOP
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x8100", ["data"] = Convert.ToBase64String([0x5A])
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "mem:8100:1", ["accessType"] = "read" })
            });

            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No memory watchpoint ID.");

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");

            const System.Reflection.BindingFlags flags =
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;

            object session = typeof(DapTestClient).GetField("_session", flags)?.GetValue(client)
                ?? throw new AssertFailedException("No debug session.");

            IDebugTarget target = typeof(DebugSession).GetField("_target", flags)?.GetValue(session) as IDebugTarget
                ?? throw new AssertFailedException("No debug target.");

            NoteReadWhileStopped(session, target, 0x8100);
            client.Request("retro/reset", []);
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().ContainSingle().Which.Should().Be(watchId);
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x8004");
            JsonObject memory = client.Request("readMemory", new() { ["memoryReference"] = "0x8100", ["count"] = 1 });
            Convert.FromBase64String(memory.String("data") ?? "").Should().Equal(0x5B);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  CONTROL-RESET in Apple II emulation is an NMI or does nothing, so it leaves an interrupted watch in place.
    /// </summary>
    /// <param name="enabled">Whether the Apple III environment lets the NMI through.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void AppleThreeEmulationResetKeepsAnInterruptedWatch(bool enabled)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xAD, 0x00, 0x03, 0xEA]); // LDA $0300; NOP
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple3",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            const System.Reflection.BindingFlags flags =
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;

            object session = typeof(DapTestClient).GetField("_session", flags)?.GetValue(client)
                ?? throw new AssertFailedException("No debug session.");

            Apple3DebugTarget target = typeof(DebugSession).GetField("_target", flags)?.GetValue(session) as Apple3DebugTarget
                ?? throw new AssertFailedException("No Apple III target.");

            Apple3Bus bus = target.Machine.Bus;
            bus.Write(0xFFDF, (byte)(Apple3Bus.IoEnable | Apple3Bus.RomEnable | 0x02 | (enabled ? Apple3Bus.NmiEnable : 0)));
            bus.Write(0xFFD3, 0xFF);
            bus.Write(0xFFEF, 0x40);
            bus.Write(0xFFE3, 0xFF);
            bus.Write(0xFFEF, 0x00);
            bus.AppleIIMode.Should().BeTrue();
            target.Load(0x0200, [0xAD, 0x00, 0x03, 0xEA]);
            target.Load(0x0300, [0x5A]);
            target.ProgramCounter = 0x0200;

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "mem:0201:1", ["accessType"] = "read" })
            });

            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No memory watchpoint ID.");

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            NoteReadWhileStopped(session, target, 0x0201);
            client.Request("retro/reset", []);
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().ContainSingle().Which.Should().Be(watchId);
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x0203");
            client.Request("evaluate", new() { ["expression"] = "A" }).String("result").Should().StartWith("$5A");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping the held Apple stops at its first instruction's end, even if it runs beside an LDIR handoff.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingHeldAppleStopsAfterItsFirstInstruction()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEA, 0xA9, 0x5A, 0x4C, 0x08, 0x02]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            // LD HL,$2000; LD DE,$E400; LD BC,2; LDIR; HALT
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x21, 0x00, 0x20, 0x11, 0x00, 0xE4, 0x01, 0x02, 0x00, 0xED, 0xB0, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x2000", ["data"] = Convert.ToBase64String([0x42, 0x43])
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference").Should().Be("0x0206");

            client.Request("evaluate", new() { ["expression"] = "A", ["frameId"] = 1 })
                .String("result").Should().StartWith("$0");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A SoftCard /// halted mid-instruction can resume without a Z80 reset; its watch stops at that completion.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SoftCard3WatchAfterHostResetStopsAtResumedBoundary()
    {
        string source = Path.GetTempFileName();
        try
        {
            File.WriteAllText(source, ".cpu Z80\n    nop\n");
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple3",
                ["softCard3"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["source"] = source,
                ["loadAddress"] = 0,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            // LD A,$5A; LD ($0100),A; INC A; HALT
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x3E, 0x5A, 0x32, 0x00, 0x01, 0x3C, 0x76])
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:0100:1", ["accessType"] = "write", ["condition"] = "A == $5A"
                })
            });

            watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No watchpoint ID.");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "z80:0x0006" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            const System.Reflection.BindingFlags flags =
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;

            object session = typeof(DapTestClient).GetField("_session", flags)?.GetValue(client)
                ?? throw new AssertFailedException("No debug session.");

            Apple3DebugTarget host = typeof(DebugSession).GetField("_target", flags)?.GetValue(session) as Apple3DebugTarget
                ?? throw new AssertFailedException("No Apple III target.");

            SoftCardDebugTarget z80 = host.Coprocessor as SoftCardDebugTarget
                ?? throw new AssertFailedException("No SoftCard target.");

            SoftCard3 card = (SoftCard3)z80.Card;

            for (int step = 0; step < 100 && card.Processor.AccessSamplingWait != Z80MemoryAccess.Write; step++)
            {
                card.StepTState(0);
            }

            card.Processor.AccessSamplingWait.Should().Be(Z80MemoryAccess.Write);
            card.Processor.Registers.PC.Should().Be(0x0005);
            z80.Completed.Should().Be(1);
            client.Request("retro/reset", []);
            card.Resets.Should().Be(1);

            card.WriteIo(0, 0x10);
            _ = card.ReadInhibited(0xFFFC);
            card.Resets.Should().Be(1);
            client.Request("continue", new() { ["threadId"] = 4 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.Int("threadId").Should().Be(4);
            stop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().Contain(watchId);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be("z80:0x0005");
        }
        finally
        {
            File.Delete(source);
        }
    }

    /// <summary>
    ///  Resetting the Z80 abandons its interrupted instruction rather than completing it.
    /// </summary>
    [TestMethod]
    public void SoftCard3ResetDoesNotCompleteAnInterruptedInstruction()
    {
        Apple3Machine machine = new(new Apple3Roms(new byte[0x1000], new byte[256]));
        SoftCard3 card = machine.Bus.InstallSoftCard(slot: 4, SoftCard3Tests.Prom());
        Apple3DebugTarget host = new(machine);
        SoftCardDebugTarget target = host.Coprocessor as SoftCardDebugTarget
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0x0000, [0x00, 0x32, 0x00, 0x01]); // NOP; LD ($0100),A
        card.TakeBus();
        target.Begin();
        for (int step = 0; step < 100 && card.Processor.AccessSamplingWait != Z80MemoryAccess.Write; step++)
        {
            card.StepTState(0);
        }

        card.Processor.AccessSamplingWait.Should().Be(Z80MemoryAccess.Write);
        target.Completed.Should().Be(1);
        ((IApple3Card)card).Reset();
        card.WriteIo(0, 0x01);
        card.WriteIo(0, 0x10);
        _ = card.ReadInhibited(0xFFFC);
        target.Completed.Should().Be(1);

        for (int step = 0; step < 100 && target.Completed == 1; step++) { card.StepTState(0); }
        target.Completed.Should().Be(2);
    }

    /// <summary>
    ///  A watchpoint pending on a removed card cannot stop on a replacement card.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void ReplacingSoftCardDiscardsPendingWatch()
    {
        string source = Path.GetTempFileName();
        try
        {
            File.WriteAllText(source, ".cpu Z80\n    nop\n");
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["source"] = source,
                ["loadAddress"] = 0x0100,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0100",
                ["data"] = Convert.ToBase64String([0x21, 0x00, 0x20, 0x11, 0x00, 0xE4, 0x01, 0x01, 0x00, 0x3E, 0xFF, 0xED, 0xA0, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x2000", ["data"] = Convert.ToBase64String([0x42])
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:E400:1", ["accessType"] = "write"
                })
            });

            watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            string hostPc = client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference") ?? throw new AssertFailedException("No host PC.");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = hostPc })
            });

            client.Request("configurationDone", []);
            JsonObject entry = client.Event("stopped");
            entry.String("reason").Should().Be("entry");
            entry.Int("threadId").Should().Be(4);
            client.Request("continue", new() { ["threadId"] = 4 });
            JsonObject hostStop = client.Event("stopped");
            hostStop.String("reason").Should().Be("instruction breakpoint");
            hostStop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 1001 })
                .String("result").Should().StartWith("$1");

            client.Request("retro/hardware", new() { ["id"] = "slot4", ["action"] = "removeCard" });
            client.Request("retro/hardware", new() { ["id"] = "slot4", ["action"] = "addSoftCard" });
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be("z80:0x0000");

            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be("z80:0x0000");
        }
        finally
        {
            File.Delete(source);
        }
    }

    /// <summary>
    ///  Continuing a beam stop during a handoff reports the Z80's pending watch before the host's next instruction.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void ContinuingBeamStopReportsPendingSoftCardWatch()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEE, 0x00, 0x03, 0x4C, 0x08, 0x02]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x06, 0x00, 0x3E, 0x5A, 0x32, 0x00, 0xE4, 0x3C, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0])
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:E400:1", ["accessType"] = "write"
                })
            });

            watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No data breakpoint ID.");

            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "scanline 0:26" })
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0208" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("function breakpoint");
            client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.Int("threadId").Should().Be(4);
            stop["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().Contain(watchId);
            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0]));
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Resetting the held Z80 is not completion of the instruction being stepped.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingHeldSoftCardContinuesAfterItsReset()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0xA9, 0x01, 0x8D, 0xC0, 0xC0, 0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF,
                0xA9, 0x01, 0x8D, 0xC0, 0xC0, 0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0xEA
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple3",
                ["softCard3"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String([0x3E, 0x55, 0xC3, 0x00, 0x00])
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x020F" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 5; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be("z80:0x0002");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  The Z80 finishes the instruction giving the Apple its bus, and its conditional watchpoint uses Z80 registers.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    /// <param name="watch">Whether the instruction has a conditional watchpoint.</param>
    /// <param name="returnBus">Whether the host eventually gives the Z80 the bus again.</param>
    [TestMethod]
    [DataRow(false, false, false)]
    [DataRow(false, false, true)]
    [DataRow(false, true, true)]
    [DataRow(true, false, true)]
    [DataRow(true, true, true)]
    [Timeout(30000)]
    public void SoftCardStepFinishesTheInstructionThatGivesTheBusAway(bool apple3, bool watch, bool returnBus)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, apple3
                ? [0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0xEE, 0x00, 0x03,
                   0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0xEA]
                : returnBus
                    ? [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEE, 0x00, 0x03,
                       0x8D, 0x00, 0xC4, 0xEA, 0x4C, 0x0B, 0x02]
                    : [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x4C, 0x05, 0x02]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(apple3
                    ? [0x3E, 0x5A, 0xD3, 0x00, 0x3C, 0x76]
                    : [0x3E, 0x5A, 0x32, 0x00, 0xE4, 0x3C, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0x00])
            });

            if (watch)
            {
                JsonObject set = client.Request("setDataBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["dataId"] = apple3 ? "bank:z80:0003:1" : "mem:C400:1",
                        ["accessType"] = apple3 ? "read" : "write",
                        ["condition"] = "A == $5A"
                    })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
                set = client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["instructionReference"] = apple3 ? "0x0208" : "0x0205"
                    })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple3 ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(watch ? "data breakpoint" : "step");
            stop.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be(apple3 ? "z80:0x0004" : "z80:0x0005");

            client.Request("evaluate", new() { ["expression"] = "A", ["frameId"] = 1001 })
                .String("result").Should().StartWith("$5A");

            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0x00]));

            if (watch)
            {
                client.Request("setDataBreakpoints", new() { ["breakpoints"] = new JsonArray() });
                client.Request("continue", new() { ["threadId"] = 1 });
                stop = client.Event("stopped");
                stop.String("reason").Should().Be("instruction breakpoint");
                stop.Int("threadId").Should().Be(1);
                client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
                    .Should().Be(apple3 ? "0x0208" : "0x0205");
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  After a host breakpoint interrupts a handoff, stepping the Z80 stops when its pending instruction drains.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SoftCardStepResumesAnInterruptedHandoff(bool apple3)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, apple3
                ? [0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0xEE, 0x00, 0x03, 0x4C, 0x08, 0x02]
                : [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEE, 0x00, 0x03, 0x4C, 0x05, 0x02]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(apple3
                    ? [0x3E, 0x5A, 0x06, 0x00, 0xD3, 0x00, 0x3C, 0x76]
                    : [0x3E, 0x5A, 0x06, 0x00, 0x32, 0x00, 0xE4, 0x3C, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300",
                ["data"] = Convert.ToBase64String([0])
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = apple3 ? "0x0208" : "0x0205"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple3 ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
                JsonObject stop = client.Event("stopped");
                stop.String("reason").Should().Be(step == 2 ? "instruction breakpoint" : "step");
                stop.Int("threadId").Should().Be(step == 2 ? 1 : 4);
            }

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = apple3 ? "0x020B" : "0x0208"
                })
            });

            client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "mem:0300:1", ["accessType"] = "write" })
            });

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject resumed = client.Event("stopped");
            resumed.String("reason").Should().Be("step");
            resumed.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 })
                .String("memoryReference").Should().Be(apple3 ? "z80:0x0006" : "z80:0x0007");

            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0]));

            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject hostStop = client.Event("stopped");
            hostStop.String("reason").Should().Be("data breakpoint");
            hostStop.Int("threadId").Should().Be(1);
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping the Z80 while the Apple has its bus waits for a handoff, or pauses if the hold persists.
    /// </summary>
    /// <param name="release">Whether the Apple gives the bus back.</param>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void SteppingSoftCardWaitsForItsBus(bool release, bool apple3)
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-softcard-hold-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            byte[] high = new byte[apple3 ? 0x1000 : 0x2000];
            byte[] loop = apple3
                ? release
                    ? [0xA2, 0xFF, 0xCA, 0xD0, 0xFD, 0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0x4C, 0x00, 0xF0]
                    : [0x4C, 0x00, 0xF0]
                : release
                    ? [0xA2, 0xFF, 0xCA, 0xD0, 0xFD, 0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x4C, 0x00, 0xE0]
                    : [0x4C, 0x00, 0xE0];

            loop.CopyTo(high, 0);
            high[^4] = 0x00;
            high[^3] = apple3 ? (byte)0xF0 : (byte)0xE0;
            if (apple3) { File.WriteAllBytes(Path.Join(folder, "apple3.rom"), high); }
            else
            {
                File.WriteAllBytes(Path.Join(folder, "APPLE IIe - CD ENHANCED - 342-0304 - A - 2764.bin"), new byte[0x2000]);
                File.WriteAllBytes(Path.Join(folder, "APPLE IIe - EF ENHANCED - 342-0303 - A - 2764.bin"), high);
                File.WriteAllBytes(Path.Join(folder, "APPLE IIe - VIDEO ENHANCED - 342-0265 - A - 2732.bin"), new byte[0x1000]);
            }

            string source = Path.Join(folder, "z80.asm");
            File.WriteAllText(source, ".cpu Z80\n.org $FE00\nhalt\n");

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["romDirectory"] = folder,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["source"] = source,
                ["loadAddress"] = 0xFE00,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iie-enhanced";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0xFE00",
                ["data"] = Convert.ToBase64String(apple3
                    ? [0x3E, 0x00, 0xD3, 0x00, 0x00]       // LD A,0; OUT ($00),A; NOP
                    : [0x3E, 0x00, 0x32, 0x00, 0xE4, 0x00]) // LD A,0; LD ($E400),A; NOP
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = apple3 ? "0xF000" : "0xE000"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 4 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(release ? "step" : "pause");
            stop.Int("threadId").Should().Be(4);
            if (!release) { stop.String("description").Should().Contain("held by a device"); }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A breakpoint after HALT is met when an interrupt returns there, not during the halt's refreshes.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void HaltedZ80MeetsTheNextBreakpointAfterItsInterrupt()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-halt-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            byte[] rom = new byte[0x1000];
            // Acknowledge the clock, save its latch, enable interrupts and return.
            byte[] handler = [0x3A, 0xE0, 0x37, 0x32, 0x00, 0x40, 0xFB, 0xED, 0x4D];
            handler.CopyTo(rom, 0x38);
            File.WriteAllBytes(Path.Join(folder, "level1.rom"), rom);
            string program = Path.Join(folder, "program.bin");
            byte[] code = new byte[0x15];
            // LD SP,$9000; IM 1; EI; CALL $8010; NOP
            byte[] setup = [0x31, 0x00, 0x90, 0xED, 0x56, 0xFB, 0xCD, 0x10, 0x80, 0x00];
            byte[] routine = [0x76, 0x31, 0x00, 0x91, 0xC9]; // HALT; LD SP,$9100; RET
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "trs80-model1",
                ["rom"] = "level1",
                ["romDirectory"] = folder,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["expansionInterface"] = true,
                ["program"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            JsonObject set = client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["instructionReference"] = "0x0038" },
                    new JsonObject { ["instructionReference"] = "0x8011" })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            (set["breakpoints"]?[1]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 6; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("retro/runUntil", new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = 0x5000 },
                ["maxCycles"] = 1000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("cycleBudgetExceeded");
            client.Event("stopped").String("reason").Should().Be("pause");
            client.Request("retro/runUntil", new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = 0x5000 },
                ["maxCycles"] = 100_000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("stopped");
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0038");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3,
                "the interrupt entered without executing the stack-changing instruction");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x8011");

            client.Request("readMemory", new() { ["memoryReference"] = "0x4000", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0x80]), "the clock handler ran before the breakpoint");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1,
                "executing LD SP starts a new stack");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Stepping the Apple while the SoftCard owns the bus pauses when the Z80 keeps it.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingAppleWaitsForItsBus(bool apple3)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllText(program, ".cpu Z80\n.org $FE00\nloop: jr loop\n");
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["source"] = program,
                ["loadAddress"] = 0xFE00,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("pause");
            stop.String("description").Should().Contain("held by a device");
            stop.Int("threadId").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  The SoftCard /// supervision timer releases a halted Z80 so an Apple III step can finish.
    /// </summary>
    /// <param name="breakAfterHold">Whether the instruction after the step has a breakpoint.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingAppleThreeWaitsForHaltedSoftCardTimer(bool breakAfterHold)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0xA9, 0x01, 0x8D, 0xC0, 0xC0, // Reset the card on its next switch.
                0xA9, 0x10, 0x8D, 0xC0, 0xC0, // Enable its switch.
                0xAD, 0xFC, 0xFF,             // Hand the bus to the Z80 and start the timer.
                0xA9, 0x5A, 0xEA              // LDA #$5A; NOP
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple3",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["softCard3"] = 4,
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String([0x76])
            });

            if (breakAfterHold)
            {
                client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x020F" })
                });
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 5; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(breakAfterHold ? "instruction breakpoint" : "step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x020F");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  An interrupt at an ordinary boundary does not execute the pending PUSH or load a new stack pointer.
    /// </summary>
    /// <param name="opcode">The interrupted instruction.</param>
    /// <param name="tapeCycles">The response cycles run by the tape-boot stepper, including a partial slice.</param>
    [TestMethod]
    [DataRow(0xE5, 0)]
    [DataRow(0x31, 0)]
    [DataRow(0xE5, 1)]
    [DataRow(0x31, 1)]
    [DataRow(0xE5, 11)]
    [DataRow(0x31, 11)]
    public void Z80InterruptBeforeInstructionKeepsItsFrame(int opcode, int tapeCycles)
    {
        Z80TestBus bus = new();
        bus.Memory[0x0200] = (byte)opcode;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { PC = 0x0200, SP = 0x8000 };
        cpu.Signals = Z80Signals.NonMaskableInterrupt;
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);

        if (tapeCycles != 0) { stepper.RunTapeBoot(tapeCycles); }
        if (tapeCycles == 0 || !cpu.IsInstructionBoundary)
        {
            do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        }

        cpu.Registers.PC.Should().Be(0x0066);
        stepper.CallStack.Depth().Should().Be(1);
        stepper.CallStack.ReturnTarget().Should().Be(((ushort)0x0200, 0x8000));
    }

    /// <summary>
    ///  An IM 0 device can supply a PUSH, RST or CALL; only the latter two stack a return address.
    /// </summary>
    /// <param name="opcode">The opcode supplied by the device.</param>
    /// <param name="frames">The number of interrupt frames.</param>
    /// <param name="tapeCycles">The response cycles run by the tape-boot stepper.</param>
    [TestMethod]
    [DataRow(0xE5, 0, 0)]
    [DataRow(0xE5, 0, 5)]
    [DataRow(0xFF, 1, 0)]
    [DataRow(0xFF, 1, 2)]
    [DataRow(0xCD, 1, 5)]
    public void Z80ModeZeroDistinguishesPushFromRestart(int opcode, int frames, int tapeCycles)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0x76; // HALT
        bus.Memory[1] = 0xE5; // PUSH HL
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, HL = 0x0001, Iff1 = true, Iff2 = true, InterruptMode = 0 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        cpu.IsWaiting.Should().BeTrue();

        cpu.InterruptData = (byte)opcode;
        cpu.Signals = Z80Signals.InterruptRequest;
        if (tapeCycles != 0) { stepper.RunTapeBoot(tapeCycles); }
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(frames);
        if (frames != 0)
        {
            stepper.CallStack.ReturnTarget().Should().Be(((ushort)(opcode == 0xCD ? 0x0003 : 0x0001), 0x8000));
        }
    }

    /// <summary>
    ///  A supplied index prefix belongs to the instruction fetched from memory, including repeated prefixes.
    /// </summary>
    /// <param name="prefix">The prefix supplied during interrupt acknowledgement.</param>
    /// <param name="opcode">The opcode following the memory prefixes.</param>
    /// <param name="repeated">Whether memory supplies another pair of prefixes first.</param>
    /// <param name="tapeCycles">The response cycles run by the tape-boot stepper.</param>
    [TestMethod]
    [DataRow(0xDD, 0xCD, false, 0)]
    [DataRow(0xFD, 0xCF, false, 5)]
    [DataRow(0xDD, 0xCD, true, 5)]
    [DataRow(0xFD, 0xE5, true, 0)]
    public void Z80ModeZeroPrefixedInstructionsKeepTheirCallFrames(int prefix, int opcode, bool repeated, int tapeCycles)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0x76; // HALT
        byte[] code = repeated
            ? [(byte)0xFD, 0xDD, (byte)opcode, 0x00, 0x20]
            : [(byte)opcode, 0x00, 0x20];

        code.CopyTo(bus.Memory, 1);
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, HL = 0x0001, Iff1 = true, Iff2 = true, InterruptMode = 0 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);

        cpu.InterruptData = (byte)prefix;
        cpu.Signals = Z80Signals.InterruptRequest;
        if (tapeCycles != 0) { stepper.RunTapeBoot(tapeCycles); }
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);

        int frames = opcode == 0xE5 ? 0 : 1;
        stepper.CallStack.Depth().Should().Be(frames);
        if (frames != 0)
        {
            ushort returned = (ushort)(1 + (repeated ? 2 : 0) + (opcode == 0xCD ? 3 : 1));
            stepper.CallStack.ReturnTarget().Should().Be((returned, 0x8000));
        }
    }

    /// <summary>
    ///  Redundant index prefixes do not change whether an ordinary instruction is a call, restart or push.
    /// </summary>
    /// <param name="opcode">The opcode following the prefixes.</param>
    [TestMethod]
    [DataRow(0xCD)]
    [DataRow(0xCF)]
    [DataRow(0xE5)]
    public void Z80PrefixedInstructionsKeepTheirCallFrames(int opcode)
    {
        Z80TestBus bus = new();
        byte[] code = [0xDD, 0xFD, (byte)opcode, 0x00, 0x20];
        code.CopyTo(bus.Memory, 0x0200);
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { PC = 0x0200, SP = 0x8000, IY = 0x0200 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);

        int frames = opcode == 0xE5 ? 0 : 1;
        stepper.CallStack.Depth().Should().Be(frames);
        if (frames != 0)
        {
            ushort returned = (ushort)(0x0202 + (opcode == 0xCD ? 3 : 1));
            stepper.CallStack.ReturnTarget().Should().Be((returned, 0x8000));
        }
    }

    /// <summary>
    ///  The call tracker uses the bytes the Z80 fetched, not an instruction that rewrote its own opcode.
    /// </summary>
    /// <param name="prefixed">Whether the instruction begins with repeated index prefixes.</param>
    /// <param name="tapeCycles">The number of cycles run through the tape-boot slice.</param>
    [TestMethod]
    [DataRow(false, 0)]
    [DataRow(false, 5)]
    [DataRow(true, 5)]
    [DataRow(true, 21)]
    public void Z80SelfModifyingOpcodeKeepsItsCaller(bool prefixed, int tapeCycles)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = prefixed ? (byte)0x79 : (byte)0x7B;
        bus.Memory[2] = 0x01;
        if (prefixed)
        {
            bus.Memory[0x0179] = 0xDD;
            bus.Memory[0x017A] = 0xFD;
        }

        bus.Memory[0x017B] = 0x32;
        bus.Memory[0x017C] = 0x7B;
        bus.Memory[0x017D] = 0x01;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, A = 0xED };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        if (tapeCycles != 0) { stepper.RunTapeBoot(tapeCycles); }
        if (tapeCycles == 0 || !cpu.IsInstructionBoundary)
        {
            do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        }

        bus.Memory[0x017B].Should().Be(0xED);
        stepper.CallStack.Depth().Should().Be(1);
        stepper.CallStack.ReturnTarget().Should().Be(((ushort)0x0003, 0x8000));
    }

    /// <summary>
    ///  A real extended SP load still starts a new stack if the opcode's memory changes after it was fetched.
    /// </summary>
    [TestMethod]
    public void Z80FetchedStackLoadForgetsItsCallerAfterMemoryChanges()
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x79;
        bus.Memory[2] = 0x01;
        byte[] code = [0xDD, 0xFD, 0xED, 0x7B, 0x00, 0x04];
        code.CopyTo(bus.Memory, 0x0179);
        bus.Memory[0x0400] = 0x00;
        bus.Memory[0x0401] = 0x70;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        do { stepper.Step(); } while (cpu.Registers.PC != 0x017D);
        bus.Memory[0x017B] = 0x00;
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.SP.Should().Be(0x7000);
        stepper.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A mode 0 supplied prefix and memory prefixes keep the caller when their instruction rewrites its opcode.
    /// </summary>
    /// <param name="tapeCycles">The response cycles run by the tape-boot stepper.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(5)]
    public void Z80ModeZeroSelfModifyingOpcodeKeepsItsCaller(int tapeCycles)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x79;
        bus.Memory[2] = 0x01;
        bus.Memory[0x0179] = 0x76;
        bus.Memory[0x017A] = 0xFD;
        bus.Memory[0x017B] = 0x32;
        bus.Memory[0x017C] = 0x7B;
        bus.Memory[0x017D] = 0x01;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, A = 0xED, Iff1 = true, Iff2 = true, InterruptMode = 0 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        cpu.InterruptData = 0xDD;
        cpu.Signals = Z80Signals.InterruptRequest;
        if (tapeCycles != 0) { stepper.RunTapeBoot(tapeCycles); }
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        bus.Memory[0x017B].Should().Be(0xED);
        stepper.CallStack.Depth().Should().Be(1);
    }

    /// <summary>
    ///  A mode 1 or 2 interrupt's acknowledge byte is not an executed stack-pointer opcode.
    /// </summary>
    /// <param name="mode">The interrupt mode.</param>
    /// <param name="data">The acknowledge byte.</param>
    [TestMethod]
    [DataRow(1, 0x31)]
    [DataRow(2, 0xF9)]
    public void Z80InterruptAcknowledgeIsNotAStackLoad(int mode, int data)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x00;
        bus.Memory[2] = 0x01;
        bus.Memory[0x0100] = 0x31;
        bus.Memory[0x20F9] = 0x00;
        bus.Memory[0x20FA] = 0x30;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with
        {
            SP = 0x8000, I = 0x20, InterruptMode = (byte)mode, Iff1 = true, Iff2 = true
        };

        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        cpu.InterruptData = (byte)data;
        cpu.Signals = Z80Signals.InterruptRequest;
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(2);
        stepper.CallStack.ReturnTarget().Should().Be(((ushort)0x0100, 0x7FFE));
    }

    /// <summary>
    ///  SoftCard call tracking sees the fetched opcode even when the host advances its Z80.
    /// </summary>
    /// <param name="hostSteps">Whether the Apple view advances the Z80.</param>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    public void SoftCardSelfModifyingOpcodeKeepsItsCaller(bool hostSteps, bool apple3)
    {
        IZ80CardHost host;
        Z80Card card;
        if (apple3)
        {
            Apple3Machine machine = new(new Apple3Roms(new byte[0x1000], new byte[256]));
            card = machine.Bus.InstallSoftCard(slot: 4, SoftCard3Tests.Prom());
            host = new Apple3DebugTarget(machine);
        }
        else
        {
            Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
            card = machine.Bus.InstallSoftCard(slot: 4);
            host = new Apple2DebugTarget(machine, Apple2Model.IIeEnhanced);
        }

        using IDisposable? disposable = host as IDisposable;
        SoftCardDebugTarget target = host.Coprocessor as SoftCardDebugTarget
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0xFE00, [0xCD, 0x79, 0xFE]);
        target.Load(0xFE79, [0x3E, 0xED, 0x32, 0x7B, 0xFE, 0x76]);
        card.TakeBus();
        card.Processor.Registers = card.Processor.Registers with { PC = 0xFE00, SP = 0xFD00 };
        target.Begin();
        for (int step = 0; step < 200 && !card.Processor.IsWaiting; step++)
        {
            if (hostSteps) { host.StepCycle(); }
            else { target.StepCycle(); }
        }

        card.Processor.IsWaiting.Should().BeTrue();
        target.Peek(0xFE7B).Should().Be(0xED);
        target.CallStack.Depth().Should().Be(1);
        target.CallStack.ReturnTarget().Should().Be(((ushort)0xFE03, 0xFD00));
    }

    /// <summary>
    ///  The SoftCard view cannot report an old Z80 fetch while only the Apple finishes its instruction.
    /// </summary>
    [TestMethod]
    public void SoftCardStepDoesNotRepeatAnOldFetchWhileTheAppleFinishes()
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
        Z80Card card = machine.Bus.InstallSoftCard(slot: 4);
        using Apple2DebugTarget host = new(machine, Apple2Model.IIeEnhanced);
        SoftCardDebugTarget target = host.Coprocessor as SoftCardDebugTarget
            ?? throw new AssertFailedException("No SoftCard target.");

        machine.Bus.Write(0x0200, 0xAD);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0x0200 };
        machine.StepCycle();
        machine.Processor.IsInstructionBoundary.Should().BeFalse();
        card.TakeBus();
        target.Load(0x0000, [0x00]);
        while (!card.Processor.FetchedOpcode) { card.Processor.StepCycle(); }
        ulong before = card.Processor.CycleCount;

        target.StepCycle().Should().BeFalse();
        card.Processor.CycleCount.Should().Be(before);
    }

    /// <summary>
    ///  The debugger steps over a routine that rewrites an instruction to resemble an SP load.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void Z80StepOverReturnsFromSelfModifyingRoutine()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x7F];
            byte[] start = [0x31, 0x00, 0x7F, 0xCD, 0x79, 0x80];
            byte[] routine = [0x3E, 0xED, 0x32, 0x7B, 0x80, 0xC9];
            start.CopyTo(code, 0);
            routine.CopyTo(code, 0x79);
            File.WriteAllBytes(program, code);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "trs80-model3",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["diskController"] = false,
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x8006");
            client.Request("evaluate", new() { ["expression"] = "SP" }).String("result").Should().StartWith("$7F00");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A prefixed SP load starts a new stack, whether its first prefix came from memory or an IM 0 device.
    /// </summary>
    /// <param name="interrupt">Whether an interrupt supplies the first prefix.</param>
    /// <param name="indirect">Whether SP is loaded from memory rather than IY.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void Z80PrefixedStackLoadsForgetOldCalls(bool interrupt, bool indirect)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x00;
        bus.Memory[2] = 0x01; // CALL $0100
        bus.Memory[0x0100] = interrupt ? (byte)0x76 : (byte)0xDD; // HALT or a prefix
        byte[] load = indirect
            ? [0xFD, 0xED, 0x7B, 0x00, 0x04]
            : [0xFD, 0xF9];

        load.CopyTo(bus.Memory, 0x0101);
        bus.Memory[0x0400] = 0x00;
        bus.Memory[0x0401] = 0x90;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, IY = 0x9000, Iff1 = true, Iff2 = true, InterruptMode = 0 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        if (interrupt)
        {
            do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
            cpu.InterruptData = 0xDD;
            cpu.Signals = Z80Signals.InterruptRequest;
            stepper.RunTapeBoot(5);
        }

        stepper.CallStack.Depth().Should().Be(1);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.SP.Should().Be(0x9000);
        stepper.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An IM 0 stack-pointer load starts a new stack even when its opcode comes from the interrupting device.
    /// </summary>
    /// <param name="prefix">Whether the device supplies the IY prefix instead of the immediate-load opcode.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void Z80ModeZeroStackLoadForgetsTheOldCalls(bool prefix)
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x00;
        bus.Memory[2] = 0x01; // CALL $0100
        bus.Memory[0x0100] = 0x76; // HALT
        bus.Memory[0x0101] = prefix ? (byte)0xF9 : (byte)0x00;
        bus.Memory[0x0102] = 0x90;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000, IY = 0x9000, Iff1 = true, Iff2 = true, InterruptMode = 0 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        cpu.InterruptData = prefix ? (byte)0xFD : (byte)0x31;
        cpu.Signals = Z80Signals.InterruptRequest;
        stepper.RunTapeBoot(5);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.SP.Should().Be(0x9000);
        stepper.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  SoftCard interrupt tracking sees NMI even when the host rather than the Z80 view advances it.
    /// </summary>
    /// <param name="hostSteps">Whether the Apple view advances complete host cycles.</param>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    public void SoftCardTracksInterruptDuringEitherCpuStep(bool hostSteps, bool apple3)
    {
        IZ80CardHost host;
        Z80Card card;
        if (apple3)
        {
            Apple3Machine machine = new(new Apple3Roms(new byte[0x1000], new byte[256]));
            card = machine.Bus.InstallSoftCard(slot: 4, SoftCard3Tests.Prom());
            host = new Apple3DebugTarget(machine);
        }
        else
        {
            Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
            card = machine.Bus.InstallSoftCard(slot: 4);
            host = new Apple2DebugTarget(machine, Apple2Model.IIeEnhanced);
        }

        using IDisposable? disposable = host as IDisposable;
        SoftCardDebugTarget target = host.Coprocessor as SoftCardDebugTarget
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0xFE00, [0xE5]); // PUSH HL
        target.Load(0x0066, [0xED, 0x45]); // RETN
        card.TakeBus();
        card.Processor.Registers = card.Processor.Registers with { PC = 0xFE00, SP = 0xFD00 };
        target.Begin();
        card.Processor.Signals = Z80Signals.NonMaskableInterrupt;
        for (int step = 0; step < 100 && target.CallStack.Depth() == 0; step++)
        {
            if (hostSteps) { host.StepCycle(); }
            else { target.StepCycle(); }
        }

        target.CallStack.Depth().Should().Be(1);
        target.CallStack.ReturnTarget().Should().Be(((ushort)0xFE00, 0xFD00));
        card.Processor.Signals = Z80Signals.None;
        for (int step = 0; step < 100 && target.CallStack.Depth() != 0; step++)
        {
            if (hostSteps) { host.StepCycle(); }
            else { target.StepCycle(); }
        }

        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  The SoftCard distinguishes an IM 0 device's PUSH from its RST.
    /// </summary>
    /// <param name="opcode">The device-supplied opcode.</param>
    /// <param name="frames">The number of interrupt frames.</param>
    [TestMethod]
    [DataRow(0xE5, 0)]
    [DataRow(0xFF, 1)]
    public void SoftCardDistinguishesModeZeroOpcodes(int opcode, int frames)
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
        SoftCard card = machine.Bus.InstallSoftCard(slot: 4);
        using Apple2DebugTarget host = new(machine, Apple2Model.IIeEnhanced);
        SoftCardDebugTarget target = host.Coprocessor as SoftCardDebugTarget
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0xFE00, [0xE5]); // PUSH HL
        card.TakeBus();
        card.Processor.Registers = card.Processor.Registers with
        {
            PC = 0xFE00, SP = 0xFD00, HL = 0xFE00, Iff1 = true, Iff2 = true, InterruptMode = 0
        };

        target.Begin();
        card.Processor.InterruptData = (byte)opcode;
        card.Processor.Signals = Z80Signals.InterruptRequest;
        byte? acknowledged = null;
        ulong start = card.Processor.CycleCount;
        do
        {
            target.StepCycle();
            ProcessorCycle cycle = card.Processor.LastCycle;
            if (cycle.Operation == BusOperation.InterruptAcknowledge) { acknowledged = cycle.Value; }
        }
        while (card.Processor.CycleCount == start || !card.Processor.IsInstructionBoundary);

        acknowledged.Should().Be((byte)opcode);
        card.Processor.Registers.SP.Should().Be(0xFCFE);
        target.Peek(0xFCFE).Should().Be(0x00);
        target.Peek(0xFCFF).Should().Be(0xFE);
        target.CallStack.Depth().Should().Be(frames);
        if (frames != 0) { target.CallStack.ReturnTarget().Should().Be(((ushort)0xFE00, 0xFD00)); }
    }

    /// <summary>
    ///  Both 8080 and 8085 steps stop in HLT without hitting the instruction after it.
    /// </summary>
    /// <param name="model100">Whether to use the 8085 Model 100 rather than the 8080 Altair.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingHaltedEightyEightyStops(bool model100)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[model100 ? 0x8000 : 2];
            code[0] = 0x76; // HLT; NOP
            File.WriteAllBytes(program, code);
            JsonObject launch = new()
            {
                ["machine"] = model100 ? "trs80-model100" : "altair",
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (model100) { launch["rom"] = program; }
            else
            {
                launch["program"] = program;
                launch["loadAddress"] = 0;
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0001" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
                client.Request("evaluate", new() { ["expression"] = "PC" })
                    .String("memoryReference").Should().Be("0x0001");
            }

            client.Request("retro/runUntil", new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = 0x5000 },
                ["maxCycles"] = 1000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("cycleBudgetExceeded");
            client.Event("stopped").String("reason").Should().Be("pause");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A 65C02 that runs WAI waits there for an interrupt, idle and not at a boundary to stop at, through traced and
    ///  untraced cycles, without ending either, and traced cycles keep the calls it was in; an interrupt takes it to its
    ///  handler.
    ///  Before, the 6502 targets stopped at a WAI.
    /// </summary>
    [TestMethod]
    public void WaitingSixtyFiveC02Idles()
    {
        // $0200: JSR $0210, which waits.
        (Processor<RecordingBus> cpu, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0x20, 0x10, 0x02);
        cpu.Bus.Memory[0x0210] = 0xCB;

        for (int cycle = 0; cycle < 100; cycle++) { stepper.Step(); }
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        stepper.IsIdle.Should().BeTrue("WAI waits for an interrupt");
        stepper.IsInstructionBoundary.Should().BeFalse("an idle CPU is not at a boundary the debugger stops at");
        stepper.CallStack.Depth().Should().Be(1, "waiting forgets no call");

        for (int cycle = 0; cycle < 1000; cycle++) { stepper.Step(); }
        stepper.CallStack.Depth().Should().Be(1);
        stepper.Run(10_000);
        stepper.IsIdle.Should().BeTrue();

        cpu.Signals |= ProcessorSignals.NonMaskableInterrupt;
        for (int cycle = 0; cycle < 20; cycle++) { stepper.Step(); }
        stepper.IsIdle.Should().BeFalse("an interrupt ends the wait");
        cpu.Bus.Accesses.Should().Contain((0xFFFB, 0x03, BusOperation.Read), "the CPU takes the NMI's vector");
    }

    /// <summary>
    ///  What a traced 6502 step returns is whether the cycle fetched an opcode, as the CPU's own
    ///  <see cref="Processor{TBus}.FetchedOpcode"/> says, on every cycle: the reset's, each instruction's, and the idle
    ///  ones of a WAI.
    /// </summary>
    [TestMethod]
    public void StepReturnsTheCpusFetchedOpcode()
    {
        // $0200: NOP, JSR $0210, where LDA #$12 and WAI.
        (Processor<RecordingBus> cpu, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0xEA, 0x20, 0x10, 0x02);
        cpu.Bus.Memory[0x0210] = 0xA9;
        cpu.Bus.Memory[0x0211] = 0x12;
        cpu.Bus.Memory[0x0212] = 0xCB;

        int fetches = 0;
        for (int cycle = 0; cycle < 60; cycle++)
        {
            bool fetched = stepper.Step();
            fetched.Should().Be(cpu.FetchedOpcode, $"cycle {cycle}");
            if (fetched) { fetches++; }
        }

        fetches.Should().Be(4, "NOP, JSR, LDA and WAI each fetch once, and the wait fetches nothing");
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
    }

    /// <summary>
    ///  A 65C02 that runs STP stops, and ends a traced run and an untraced one, each from a CPU that reaches the STP
    ///  itself.
    /// </summary>
    [TestMethod]
    public void StoppedSixtyFiveC02EndsTheRun()
    {
        (_, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0xDB);
        Action step = () =>
        {
            for (int cycle = 0; cycle < 100; cycle++) { stepper.Step(); }
        };

        step.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Stopped.");
        stepper.IsIdle.Should().BeFalse();

        (Processor<RecordingBus> cpu, Mos6502Stepper<Wdc65C02TestCore> untraced) = Wdc65C02(0xDB);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
        Action run = () => untraced.Run(100);
        run.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Stopped.");
    }

    /// <summary>
    ///  An NMOS JAM, where the blank ROM's reset vector points, stops the 6502, and ends a traced run and an untraced
    ///  one, each from a machine that reaches the JAM itself.
    /// </summary>
    [TestMethod]
    public void JammedSixtyFiveOhTwoEndsTheRun()
    {
        Apple1Machine machine = Apple1();
        machine.Bus.Write(0x0000, 0x02);
        IDebugTarget target = new Apple1DebugTarget(machine);

        Action step = () =>
        {
            for (int cycle = 0; cycle < 100; cycle++) { target.StepCycle(); }
        };

        step.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
        target.IsIdle.Should().BeFalse();
        machine.Processor.Registers.ProgramCounter.Should().Be(0x0001, "the JAM at $0000 stopped it");

        Apple1Machine untraced = Apple1();
        untraced.Bus.Write(0x0000, 0x02);
        Action run = () => new Apple1DebugTarget(untraced).RunCycles(100);
        run.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
    }

    // These machines have no beam breakpoint. Stop just after a read and record the actual bus cycle.
    private static void NoteReadWhileStopped(object session, IDebugTarget target, ushort address)
    {
        const System.Reflection.BindingFlags flags =
            System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;

        object hits = typeof(DebugSession).GetField("_dataHits", flags)?.GetValue(session)
            ?? throw new AssertFailedException("No data hit list.");

        System.Reflection.MethodInfo note = typeof(DebugSession).GetMethod("Watch", flags)
            ?? throw new AssertFailedException("No data watch method.");

        bool read = false;
        for (int cycle = 0; cycle < 100 && !read; cycle++)
        {
            target.StepCycle();
            ProcessorCycle last = target.LastCycle;
            read = last.Operation == BusOperation.Read && last.Address == address && !last.IsStalled && !last.IsOpcodeFetch;
            if (read) { note.Invoke(session, [last, null, hits]); }
        }

        read.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeFalse();
    }

    // An Apple-1 with blank ROMs, whose reset vector is $0000.
    private static Apple1Machine Apple1() => new(
        new Apple1Configuration(),
        new Apple1Roms(new byte[Apple1Roms.MonitorSize], new byte[Apple1Roms.CharacterGeneratorSize], new byte[Apple1Roms.CassetteSize]));

    // A WDC 65C02 reset to the code given at $0200, with its stepper. The NMI vector is $0300, whose zeros are BRKs
    // through the IRQ vector, $0000, more BRKs: none reaches a WAI or STP.
    private static (Processor<RecordingBus> Cpu, Mos6502Stepper<Wdc65C02TestCore> Stepper) Wdc65C02(params byte[] code)
    {
        RecordingBus bus = new();
        code.CopyTo(bus.Memory, 0x0200);
        bus.Memory[0xFFFD] = 0x02;
        bus.Memory[0xFFFB] = 0x03;
        Processor<RecordingBus> cpu = new(bus, ProcessorVariant.Wdc65C02);
        cpu.Reset();
        return (cpu, new(new Wdc65C02TestCore(cpu), address => bus.Memory[address]));
    }

}
