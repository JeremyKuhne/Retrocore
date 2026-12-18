// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Stepping the Apple and its SoftCard's Z80, which share the bus, and the data watchpoints either CPU hits.
/// </summary>
[TestClass]
public class SoftCardStepTests
{
    /// <summary>
    ///  Stepping the held Apple stops at its first instruction's end, even when it takes only one cycle.
    /// </summary>
    /// <param name="singleCycle">Whether the Apple runs a one-cycle 65C02 NOP instead of a two-cycle NOP.</param>
    /// <param name="breakpoint">Whether a breakpoint is at the following instruction.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void SteppingHeldAppleStopsAfterItsFirstInstruction(bool singleCycle, bool breakpoint)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, singleCycle
                ? [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x03, 0xEE, 0x00, 0x03]
                : [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEA, 0xA9, 0x5A, 0x4C, 0x08, 0x02]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = singleCycle ? "iie-enhanced" : "iiplus",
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
                ["data"] = Convert.ToBase64String(singleCycle
                    ? [0x21, 0x34, 0x12, 0x22, 0x00, 0xE4]
                    : [0x21, 0x00, 0x20, 0x11, 0x00, 0xE4, 0x01, 0x02, 0x00, 0xED, 0xB0, 0x76])
            });

            if (singleCycle)
            {
                client.Request("writeMemory", new()
                {
                    ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0])
                });

                JsonObject watch = client.Request("setDataBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject
                    {
                        ["dataId"] = "mem:0300:1", ["accessType"] = "write"
                    })
                });

                watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
                if (breakpoint)
                {
                    client.Request("setInstructionBreakpoints", new()
                    {
                        ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0206" })
                    });
                }
            }
            else
            {
                client.Request("writeMemory", new()
                {
                    ["memoryReference"] = "z80:0x2000", ["data"] = Convert.ToBase64String([0x42, 0x43])
                });
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            for (int step = 0; step < (singleCycle ? 1 : 3); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(breakpoint ? "instruction breakpoint" : "step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference").Should().Be("0x0206");

            client.Request("evaluate", new() { ["expression"] = "A", ["frameId"] = 1 })
                .String("result").Should().StartWith("$0");

            if (singleCycle)
            {
                client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                    .String("data").Should().Be(Convert.ToBase64String([0]));

                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("data breakpoint");
                client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                    .String("memoryReference").Should().Be("0x0209");

                client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                    .String("data").Should().Be(Convert.ToBase64String([1]));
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
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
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
    ///  The SoftCard view cannot report an old Z80 fetch while only the Apple finishes its instruction.
    /// </summary>
    [TestMethod]
    public void SoftCardStepDoesNotRepeatAnOldFetchWhileTheAppleFinishes()
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
        Z80Card card = machine.Bus.InstallSoftCard(slot: 4);
        using Apple2DebugTarget host = new(machine, Apple2Model.IIeEnhanced);
        SoftCardDebugProcessor target = host.Processors.ElementAtOrDefault(1) as SoftCardDebugProcessor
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
            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 8193 })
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

            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 8193 })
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
    ///  A watch already hit before the host reset follows the interrupted Z80 instruction if it resumes.
    /// </summary>
    /// <param name="variant">The host and whether its Z80 is actually reset at the next handoff.</param>
    [TestMethod]
    [DataRow("apple3-resume")]
    [DataRow("apple3-reset")]
    [DataRow("apple2-resume")]
    [DataRow("apple2-reset")]
    [Timeout(30000)]
    public void PendingSoftCardWatchSurvivesOnlyAResumedInstruction(string variant)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple3 = variant.StartsWith("apple3", StringComparison.Ordinal);
            bool reset = variant.EndsWith("reset", StringComparison.Ordinal);
            byte[] hostCode = apple3
                ? [0xA9, 0x10, 0x8D, 0xC0, 0xC0, 0xAD, 0xFC, 0xFF, 0xEE, 0x00, 0x03, 0x4C, 0x08, 0x02]
                : [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEE, 0x00, 0x03, 0x4C, 0x05, 0x02];

            byte[] cardCode = apple3
                ? [0x3E, 0x5A, 0x06, 0x00, 0xD3, 0x00, 0x3C, 0x76]
                : [0x3E, 0x5A, 0x06, 0x00, 0x32, 0x00, 0xE4, 0x3C, 0x76];

            File.WriteAllBytes(program, hostCode);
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

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(cardCode)
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:0005:1", ["accessType"] = "read"
                })
            });

            watch["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            int watchId = watch["breakpoints"]?[0]?["id"]?.GetValue<int>()
                ?? throw new AssertFailedException("No watchpoint ID.");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = apple3 ? "0x0208" : "0x0205"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple3 ? 3 : 2); step++) { Step(1); }
            Step(4);
            Step(4);
            JsonObject handoff = Step(4);
            handoff.String("reason").Should().Be("instruction breakpoint");
            handoff.Int("threadId").Should().Be(1);

            const System.Reflection.BindingFlags flags =
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;

            object session = typeof(DapTestClient).GetField("_session", flags)?.GetValue(client)
                ?? throw new AssertFailedException("No debug session.");

            IDebugTarget host = typeof(DebugSession).GetField("_target", flags)?.GetValue(session) as IDebugTarget
                ?? throw new AssertFailedException("No host target.");

            SoftCardDebugProcessor z80 = host.Processors.ElementAtOrDefault(1) as SoftCardDebugProcessor
                ?? throw new AssertFailedException("No SoftCard target.");

            var pending = typeof(DebugSession).GetField("_coprocessorDataHits", flags)?.GetValue(session) as System.Collections.ICollection
                ?? throw new AssertFailedException("No pending watch list.");

            pending.Count.Should().Be(1);
            z80.Card.Processor.IsInstructionBoundary.Should().BeFalse();
            client.Request("retro/reset", []);
            if (apple3)
            {
                SoftCard3 card = (SoftCard3)z80.Card;
                if (reset) { card.WriteIo(0, 0x01); }
                card.WriteIo(0, 0x10);
                _ = card.ReadInhibited(0xFFFC);
            }
            else if (reset)
            {
                ((SoftCard)z80.Card).Switch();
            }
            else
            {
                z80.Card.TakeBus();
            }

            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            JsonObject stopped = Step(4);
            stopped.String("reason").Should().Be(reset ? "step" : "data breakpoint");
            stopped.Int("threadId").Should().Be(4);
            if (!reset)
            {
                stopped["hitBreakpointIds"]?.AsArray().Select(id => id?.GetValue<int>()).Should().Contain(watchId);
                client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                    .String("memoryReference").Should().Be(apple3 ? "z80:0x0006" : "z80:0x0007");
            }

            JsonObject Step(int thread)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                return client.Event("stopped");
            }
        }
        finally
        {
            File.Delete(program);
        }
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
            client.Request("evaluate", new() { ["expression"] = "BC", ["frameId"] = 8193 })
                .String("result").Should().StartWith("$1");

            client.Request("retro/hardware", new() { ["id"] = "slot4", ["action"] = "removeCard" });
            client.Request("retro/hardware", new() { ["id"] = "slot4", ["action"] = "addSoftCard" });
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                .String("memoryReference").Should().Be("z80:0x0000");

            client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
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
    ///  Resuming a deferred SoftCard watch checks the active host's next breakpoint before either CPU runs.
    /// </summary>
    /// <param name="resume">Whether to step the inactive Z80 or continue.</param>
    [TestMethod]
    [DataRow("stepIn")]
    [DataRow("continue")]
    [Timeout(30000)]
    public void ResumingSoftCardWatchChecksTheHostBreakpoint(string resume)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEA, 0xEE, 0x00, 0x03, 0x4C, 0x06, 0x02]);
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

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0])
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
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = "bank:z80:E400:1", ["accessType"] = "write"
                })
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0206" })
            });

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference").Should().Be("0x0206");

            client.Request(resume, new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("instruction breakpoint");
            stop.Int("threadId").Should().Be(1);
            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0]), "the host's INC has not run");

            client.Request("stepIn", new() { ["threadId"] = 4, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([1]), "the previously hit breakpoint is passed once");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping a halted SoftCard after its timer releases the bus does not execute the host instead.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingYieldedHaltedSoftCardStopsBeforeTheHostRuns()
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program,
            [
                0xA9, 0x01, 0x8D, 0xC0, 0xC0, // Reset the Z80 at its next switch
                0xA9, 0x10, 0x8D, 0xC0, 0xC0, // Enable the switch
                0xAD, 0xFC, 0xFF, 0xEA,       // Give the Z80 the bus; NOP
                0xEE, 0x00, 0x03, 0x4C, 0x0E, 0x02 // INC $0300; JMP $020E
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
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300",
                ["data"] = Convert.ToBase64String([0x00])
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 5; step++) { Step(1); }
            Step(4).String("reason").Should().Be("step");
            Step(4).String("reason").Should().Be("step");
            Step(1).String("reason").Should().Be("step");
            Memory().Should().Be(0);
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0211" })
            });

            JsonObject wait = Step(4);
            wait.String("reason").Should().Be("step");
            wait.Int("threadId").Should().Be(4);
            Memory().Should().Be(0);

            JsonObject host = Step(1);
            host.String("reason").Should().Be("instruction breakpoint");
            host.Int("threadId").Should().Be(1);
            Memory().Should().Be(1);

            JsonObject Step(int thread)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                return client.Event("stopped");
            }

            byte Memory()
            {
                JsonObject result = client.Request("readMemory", new()
                {
                    ["memoryReference"] = "0x0300", ["count"] = 1
                });

                string data = result.String("data") ?? throw new AssertFailedException("No memory data.");
                return Convert.FromBase64String(data)[0];
            }
        }
        finally
        {
            File.Delete(program);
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
    ///  Stepping a Z80 halted without the bus, whose card starts it from zero at the next switch after the Apple's
    ///  RESET, waits for the bus as for a hold: it runs the Z80's first instruction once the Apple switches, or pauses.
    /// </summary>
    /// <param name="release">Whether the Apple's reset code gives the Z80 the bus.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(60000)]
    public void SteppingHaltedZ80WithAQueuedRestartWaitsForItsBus(bool release)
    {
        string program = Path.GetTempFileName();
        try
        {
            // LDA #0, STA $C400 and JMP $0205; at $0210 the warm start: the same switch, or a loop.
            byte[] code = new byte[0x18];
            byte[] start = [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x4C, 0x05, 0x02];
            byte[] warm = release ? [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x4C, 0x15, 0x02] : [0x4C, 0x10, 0x02];
            start.CopyTo(code, 0);
            warm.CopyTo(code, 0x10);

            File.WriteAllBytes(program, code);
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

            // NOP and HALT; RESET warm-starts the Apple at $0210 through the soft entry vector.
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String([0x00, 0x76])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x03F2", ["data"] = Convert.ToBase64String([0x10, 0x02, 0x02 ^ 0xA5])
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Step(1).String("reason").Should().Be("step");
            Step(1).String("reason").Should().Be("step");
            Step(4).String("reason").Should().Be("step");
            Step(4).String("reason").Should().Be("step");
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                .String("memoryReference").Should().Be("z80:0x0002", "the Z80 has halted");

            client.Request("retro/reset", []);
            JsonObject stop = Step(4);
            stop.Int("threadId").Should().Be(4);
            if (release)
            {
                stop.String("reason").Should().Be("step");
                client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                    .String("memoryReference").Should().Be("z80:0x0001", "the Z80 started over and ran its NOP");
            }
            else
            {
                stop.String("reason").Should().Be("pause");
                stop.String("description").Should().Contain("held by a device");
            }

            JsonObject Step(int thread)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                return client.Event("stopped");
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stepping the held Apple runs its next instruction once the Z80 gives the bus back: the mirror of the Z80's step
    ///  that waits for its bus and then runs. No modelled Apple whose 6502 can host a SoftCard has WAI, so a waiting
    ///  Apple held by the Z80 is not tested.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void SteppingAppleRunsOnceTheZ80GivesTheBusBack(bool apple3)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllText(program, apple3
                ? ".cpu Z80\n.org $FE00\n    ld b,$10\nwait: djnz wait\n    out [$00],a\nloop: jr loop\n"
                : ".cpu Z80\n.org $FE00\n    ld b,$10\nwait: djnz wait\n    ld [$E400],a\nloop: jr loop\n");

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
            string before = client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference") ?? throw new AssertFailedException("No Apple PC.");

            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.Int("threadId").Should().Be(1);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference").Should().NotBe(before, "the Apple ran its instruction");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A step of the Z80 that finishes its instruction beside the Apple meets a breakpoint where it ends, once: going
    ///  on with the bus does not stop there again.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingZ80BesideTheAppleMeetsItsBreakpointOnce()
    {
        string program = Path.GetTempFileName();
        try
        {
            // LDA #0, STA $C400, NOP, STA $C400 and JMP $0209.
            File.WriteAllBytes(program, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0xEA, 0x8D, 0x00, 0xC4, 0x4C, 0x09, 0x02]);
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

            // LD A,$5A; LD B,0; LD ($E400),A, which gives the bus back and finishes beside the Apple; INC A; HALT.
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String([0x3E, 0x5A, 0x06, 0x00, 0x32, 0x00, 0xE4, 0x3C, 0x76])
            });

            Breakpoints("0x0205");
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Step(1).String("reason").Should().Be("step");
            Step(1).String("reason").Should().Be("step");
            Step(4).String("reason").Should().Be("step");
            Step(4).String("reason").Should().Be("step");
            JsonObject handoff = Step(4);
            handoff.String("reason").Should().Be("instruction breakpoint");
            handoff.Int("threadId").Should().Be(1);

            Breakpoints("z80:0x0007", "z80:0x0008");
            JsonObject beside = Step(4);
            beside.String("reason").Should().Be("instruction breakpoint");
            beside.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                .String("memoryReference").Should().Be("z80:0x0007");

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject next = client.Event("stopped");
            next.String("reason").Should().Be("instruction breakpoint");
            next.Int("threadId").Should().Be(4);
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 8193 })
                .String("memoryReference").Should().Be("z80:0x0008", "the breakpoint at $0007 was met once");

            void Breakpoints(params string[] addresses) => client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray([.. addresses.Select(address =>
                    (JsonNode)new JsonObject { ["instructionReference"] = address })])
            });

            JsonObject Step(int thread)
            {
                client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                return client.Event("stopped");
            }
        }
        finally
        {
            File.Delete(program);
        }
    }
}
