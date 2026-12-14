// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Debugger steps through a device's hold on the CPU: a step waits the hold out and runs the held instruction,
///  checking the breakpoint where the hold ends, and pauses if the hold lasts.
/// </summary>
[TestClass]
public class StepHoldTests
{
    /// <summary>
    ///  A disk controller's temporary HALT does not end a step over or out of a 6809 subroutine.
    /// </summary>
    /// <param name="outOf">Whether the step starts inside the subroutine.</param>
    /// <param name="watch">Whether a data breakpoint stops on the write that starts the hold.</param>
    /// <param name="longSeek">Whether the controller seeks for more than a million CPU cycles.</param>
    /// <param name="breakAfterHold">Whether to stop at the instruction after the held NOP.</param>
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
                    }, new JsonObject
                    {
                        ["dataId"] = "mem:10000:1", ["accessType"] = "write"
                    })
                });

                (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
                // An id past a 16-bit CPU's addresses names nothing.
                (set["breakpoints"]?[1]?["verified"]?.GetValue<bool>()).Should().BeFalse();
                (set["breakpoints"]?[1]?["message"]?.GetValue<string>()).Should().Contain("'mem:10000:1' is not a Retrocore data breakpoint.");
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
}
