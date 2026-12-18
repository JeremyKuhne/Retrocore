// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Hosting;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A stack trace marks a caller suspended by the stack pointer as it is when the trace is built, not as the last
///  instruction followed left it, so a stack pointer changed while stopped marks the trace at once.
/// </summary>
[TestClass]
public class SuspendedFrameTests
{
    // The SoftCard's Z80 thread.
    private const int SoftCardThread = 4;

    private static readonly string s_osiSources = Path.Join(AppContext.BaseDirectory, "Inputs", "Osi");

    /// <summary>
    ///  Stopped in a routine its program called, the caller is active; with the stack pointer moved above the call's
    ///  frame while stopped, the trace marks the caller suspended, and with it moved back, active again.
    /// </summary>
    /// <param name="machine">
    ///  The launch's machine, which picks the CPU and its call tracker; <c>softcard</c> is an Apple II Plus whose
    ///  program hands the bus to a SoftCard, whose Z80 thread makes the call.
    /// </param>
    [TestMethod]
    [DataRow("apple2")]
    [DataRow("trs80-model1")]
    [DataRow("altair")]
    [DataRow("coco")]
    [DataRow("osi400")]
    [DataRow("softcard")]
    [Timeout(30000)]
    public void StackPointerSetWhileStoppedMarksTheTrace(string machine)
    {
        string program = Path.GetTempFileName();
        try
        {
            // Load the stack pointer, call the routine at +$10, which loops where it is.
            (int Address, byte[] Setup, byte[] Routine, int Steps, int Called, int Moved) shape = machine switch
            {
                // LDX #$FF; TXS; JSR $0210. JMP $0210. S is $FD in the routine.
                "apple2" => (0x0200, [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02], [0x4C, 0x10, 0x02], 3, 0xFD, 0xFF),

                // The Z80's LD SP,$9000, or the 8080's LXI SP,$9000; CALL $8010. JP $8010.
                "trs80-model1" or "altair" =>
                    (0x8000, [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80], [0xC3, 0x10, 0x80], 2, 0x8FFE, 0x9000),

                // LDS #$03FF; JSR $0210. BRA *.
                "coco" => (0x0200, [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10], [0x20, 0xFE], 2, 0x03FD, 0x03FF),

                // The 6800's LDS #$03FF; JSR $0210. BRA *.
                "osi400" => (0x0200, [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10], [0x20, 0xFE], 2, 0x03FD, 0x03FF),

                // The Apple's LDA #0; STA $C400 hands the bus to the SoftCard in slot 4; JMP $0205. The Z80's program
                // is written below.
                "softcard" => (0x0200, [0xA9, 0x00, 0x8D, 0x00, 0xC4, 0x4C, 0x05, 0x02], [], 2, 0x2FFE, 0x3000),
                _ => throw new ArgumentOutOfRangeException(nameof(machine), machine, "No program for this machine.")
            };

            (int address, byte[] setup, byte[] routine, int steps, int called, int moved) = shape;

            byte[] code = new byte[0x10 + routine.Length];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            bool softCard = machine == "softcard";
            JsonObject launch = new()
            {
                ["machine"] = softCard ? "apple2" : machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (machine is "apple2" or "softcard")
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            if (softCard)
            {
                launch["softCard"] = 4;
                launch["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs");
            }
            else if (machine == "osi400")
            {
                launch["model"] = "6800";
                launch["sdkRoms"] = s_osiSources;
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            if (softCard)
            {
                // LD SP,$3000; CALL $0010. At $0010, JR $.
                byte[] z80 = new byte[0x12];
                ((byte[])[0x31, 0x00, 0x30, 0xCD, 0x10, 0x00]).CopyTo(z80, 0);
                ((byte[])[0x18, 0xFE]).CopyTo(z80, 0x10);
                client.Request("writeMemory", new()
                {
                    ["memoryReference"] = "z80:0x0000", ["data"] = Convert.ToBase64String(z80)
                });
            }

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            int thread = softCard ? SoftCardThread : 1;
            if (softCard)
            {
                for (int step = 0; step < 2; step++)
                {
                    client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
                    client.Event("stopped").String("reason").Should().Be("step");
                }
            }

            object session = Field(client, "_session");
            IDebugTarget machineTarget = (IDebugTarget)Field(session, "_target");
            IDebugTarget target = softCard
                ? machineTarget.Processors.ElementAtOrDefault(1) as IDebugTarget
                    ?? throw new AssertFailedException("No SoftCard.")
                : machineTarget;

            target.Processor.StackPointer.Should().Be(called);
            Caller(client, thread).String("name").Should().NotEndWith("(suspended)");

            // No request writes the stack pointer while stopped today, so the test sets it on the CPU directly. It
            // skips on purpose the tracker reset a real writer would make, leaving stale frames, a state the trace
            // must still handle; Invalidate clears only the session's cached frames.
            SetStackPointer(target, moved);
            Invalidate(session);
            JsonObject caller = Caller(client, thread);
            caller.String("name").Should().EndWith(" (suspended)", "the stack pointer is now above the call's frame");
            caller.String("presentationHint").Should().Be("subtle");

            SetStackPointer(target, called);
            Invalidate(session);
            Caller(client, thread).String("name").Should().NotEndWith("(suspended)");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A 64's 6510 held by the VIC-II's RDY partway through an RTS has moved S past its caller's return address, a
    ///  frame that ends only when the RTS does: the trace judges the caller by the S of the last instruction followed,
    ///  so it is not marked suspended.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void CallerOfAReturnHeldPartwayIsNotSuspended()
    {
        string program = Path.GetTempFileName();
        try
        {
            // LDA #$1B; STA $D011 turns the display on, for bad lines. Loop: JSR $200C; JMP Loop. At $200C, RTS.
            File.WriteAllBytes(program,
                [0xA9, 0x1B, 0x8D, 0x11, 0xD0, 0x20, 0x0C, 0x20, 0x4C, 0x05, 0x20, 0xEA, 0x60]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c64",
                ["program"] = program,
                ["loadAddress"] = 0x2000,
                ["bootSeconds"] = 0,
                ["controllers"] = false,
                ["sound"] = "off",
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            // Stopped, run the CPU a cycle at a time, as a step does, until a bad line holds it in the RTS with S past
            // the return address the JSR pushed: two above the S the JSR left. One above it, the low byte is pulled but
            // the high byte is not, so the frame still holds.
            object session = Field(client, "_session");
            IDebugTarget target = (IDebugTarget)Field(session, "_target");
            int called = -1;
            bool held = false;
            for (int cycle = 0; cycle < 400_000 && !held; cycle++)
            {
                target.Processor.StepCycle();
                if (target.Processor.IsInstructionBoundary && target.Processor.CallStack.Depth() == 1)
                {
                    called = target.Processor.StackPointer;
                }

                IDebugProcessor cpu = target.Processor;
                bool partway = cpu.IsHeld && !cpu.IsInstructionBoundary;
                held = partway && called >= 0 && cpu.CallStack.Depth() == 1 && cpu.StackPointer > called + 1;
            }

            held.Should().BeTrue("a bad line holds the RTS after it has moved S");
            target.Processor.CallStack.IsSuspended(1, target.Processor.StackPointer)
                .Should().BeTrue("the shown S would mark the caller");

            Invalidate(session);
            Caller(client, 1).String("name").Should().NotEndWith("(suspended)");
        }
        finally
        {
            File.Delete(program);
        }
    }

    // The stack trace's second frame, the routine's caller.
    private static JsonObject Caller(DapTestClient client, int thread)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = thread });
        trace.Int("totalFrames").Should().Be(2);
        return trace["stackFrames"]?[1]?.AsObject() ?? throw new AssertFailedException("No caller frame.");
    }

    // Sets the CPU's stack pointer, as its registers name it, through the target's machine or SoftCard.
    private static void SetStackPointer(IDebugTarget target, int value)
    {
        if (target is SoftCardDebugTarget softCard)
        {
            Z80Registers z80 = softCard.Card.Processor.Registers;
            z80.SP = (ushort)value;
            softCard.Card.Processor.Registers = z80;
            target.Processor.StackPointer.Should().Be(value);
            return;
        }

        object machine = Field(target, "_machine");
        PropertyInfo processor = machine.GetType().GetProperty("Processor")
            ?? throw new AssertFailedException("No processor.");

        object cpu = processor.GetValue(machine) ?? throw new AssertFailedException("No processor.");
        PropertyInfo registers = cpu.GetType().GetProperty("Registers")
            ?? throw new AssertFailedException("No registers.");

        object values = registers.GetValue(cpu) ?? throw new AssertFailedException("No registers.");
        PropertyInfo stack = values.GetType().GetProperty("StackPointer")
            ?? values.GetType().GetProperty("SP")
            ?? values.GetType().GetProperty("S")
            ?? throw new AssertFailedException("No stack pointer.");

        stack.SetValue(values, Convert.ChangeType(value, stack.PropertyType, provider: null));
        registers.SetValue(cpu, values);
        target.Processor.StackPointer.Should().Be(value);
    }

    private static void Invalidate(object session)
    {
        const BindingFlags Private = BindingFlags.Instance | BindingFlags.NonPublic;
        MethodInfo invalidate = typeof(DebugSession).GetMethod("Invalidate", Private)
            ?? throw new AssertFailedException("No Invalidate method.");

        invalidate.Invoke(session, parameters: null);
    }

    // A private field, of the object's type or a base type.
    private static object Field(object owner, string name)
    {
        for (Type? type = owner.GetType(); type is not null; type = type.BaseType)
        {
            const BindingFlags Declared = BindingFlags.Instance | BindingFlags.NonPublic | BindingFlags.DeclaredOnly;
            if (type.GetField(name, Declared) is { } field)
            {
                return field.GetValue(owner) ?? throw new AssertFailedException($"{name} is null.");
            }
        }

        throw new AssertFailedException($"No {name} field.");
    }
}
