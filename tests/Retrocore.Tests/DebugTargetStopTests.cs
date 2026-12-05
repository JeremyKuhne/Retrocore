// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Apple1;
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
    ///  An IRQ waking SYNC records its own frame without treating the following LDS as executed.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void InterruptWakingSyncKeepsTheCaller()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x26];
            byte[] setup =
            [
                0x10, 0xCE, 0x03, 0xFF,       // LDS #$03FF
                0x1C, 0xEF,                   // Unmask IRQ.
                0x86, 0x05, 0xB7, 0xFF, 0x01, // Enable horizontal IRQ.
                0xBD, 0x02, 0x20, 0x12        // JSR $0220; NOP
            ];

            byte[] routine = [0x13, 0x10, 0xCE, 0x04, 0x00, 0x39]; // SYNC; LDS #$0400; RTS
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x20);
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

            string vector = client.Request("readMemory", new() { ["memoryReference"] = "0xFFF8", ["count"] = 2 })
                .String("data") ?? throw new AssertFailedException("No IRQ vector was read.");

            byte[] bytes = Convert.FromBase64String(vector);
            string handler = $"0x{(bytes[0] << 8 | bytes[1]):X4}";
            JsonObject set = client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = handler })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 6; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be(handler);
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3);
        }
        finally
        {
            File.Delete(program);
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
                    stop.String("reason").Should().Be("step");
                    stop.Int("threadId").Should().Be(4, "the active Z80 is waiting for an interrupt");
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
