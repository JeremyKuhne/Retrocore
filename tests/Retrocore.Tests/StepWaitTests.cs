// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Debugger steps over a CPU waiting for an interrupt: a step stops at the wait, without running or meeting the
///  breakpoint on the instruction after it, and a step that runs past its budget pauses rather than failing.
/// </summary>
[TestClass]
public class StepWaitTests
{
    /// <summary>
    ///  Stepping a 6809 SYNC stops when it waits, without hitting the following instruction's breakpoint. Step out
    ///  stops in a waiting subroutine as well, even though its caller has not resumed. Stepping again, with nothing to
    ///  end the wait, pauses at the step's budget, still at the wait.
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
                client.Event("stopped").String("reason").Should().Be(step == 0 ? "step" : "pause",
                    "a step into a wait stops there; one that starts in it runs until its budget, as nothing ends it");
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
                client.Event("stopped").String("reason").Should().Be(step == 0 ? "step" : "pause",
                    "a step into a wait stops there; one that starts in it runs until its budget, as nothing ends it");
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
    ///  Stepping a halted Z80 stops at the wait, stepping again pauses at the step's budget, and neither the steps nor
    ///  running on meet the breakpoint at its idle PC, the instruction after the HALT, which has not run.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingHaltedZ80KeepsItsBreakpointBoundary()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllText(program, ".cpu Z80\n.org $8000\nhalt\nnop\n");
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "trs80-model1",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["source"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x8001" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be(step == 0 ? "step" : "pause",
                    "a step into a wait stops there; one that starts in it runs until its budget, as nothing ends it");
                client.Request("evaluate", new() { ["expression"] = "PC" })
                    .String("memoryReference").Should().Be("0x8001", "a halted Z80 waits at the instruction after its HALT");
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

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x8011");

            client.Request("readMemory", new() { ["memoryReference"] = "0x4000", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0x80]), "the clock handler ran before the breakpoint");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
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
    ///  A step that does not finish within its budget pauses where it is, between instructions, rather than failing.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void StepPastItsBudgetPauses()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x12];
            byte[] setup = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10]; // LDS #$03FF; JSR $0210
            setup.CopyTo(code, 0);
            code[0x10] = 0x20; // BRA *
            code[0x11] = 0xFE;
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
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");

            client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("pause");
            stop.String("description").Should().Contain("did not finish within 1,000,000 instructions");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0210", "the routine loops on its BRA");
        }
        finally
        {
            File.Delete(program);
        }
    }
}
