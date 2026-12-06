// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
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
    private static readonly string s_osiSources = Path.Join(AppContext.BaseDirectory, "Inputs", "Osi");

    /// <summary>
    ///  Stopped in a routine its program called, the caller is active; with the stack pointer moved above the call's
    ///  frame while stopped, the trace marks the caller suspended, and with it moved back, active again.
    /// </summary>
    /// <param name="machine">The launch's machine, which picks the CPU and its call tracker.</param>
    [TestMethod]
    [DataRow("apple2")]
    [DataRow("trs80-model1")]
    [DataRow("altair")]
    [DataRow("coco")]
    [DataRow("osi400")]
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

                // LD SP,$9000; CALL $8010. JP $8010.
                "trs80-model1" or "altair" => (0x8000, [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80], [0xC3, 0x10, 0x80], 2, 0x8FFE, 0x9000),

                // LDS #$03FF; JSR $0210. BRA *.
                "coco" => (0x0200, [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10], [0x20, 0xFE], 2, 0x03FD, 0x03FF),

                // The 6800's LDS #$03FF; JSR $0210. BRA *.
                _ => (0x0200, [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10], [0x20, 0xFE], 2, 0x03FD, 0x03FF)
            };

            (int address, byte[] setup, byte[] routine, int steps, int called, int moved) = shape;

            byte[] code = new byte[0x10 + routine.Length];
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

            if (machine == "apple2")
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }
            else if (machine == "osi400")
            {
                launch["model"] = "6800";
                launch["sdkRoms"] = s_osiSources;
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            object session = Field(client, "_session");
            IDebugTarget target = (IDebugTarget)Field(session, "_target");
            target.StackPointer.Should().Be(called);
            Caller(client).String("name").Should().NotEndWith("(suspended)");

            // What a debugger write does: the stack pointer changes, and the session forgets the frames it built.
            SetStackPointer(target, moved);
            Invalidate(session);
            JsonObject caller = Caller(client);
            caller.String("name").Should().EndWith(" (suspended)", "the stack pointer is now above the call's frame");
            caller.String("presentationHint").Should().Be("subtle");

            SetStackPointer(target, called);
            Invalidate(session);
            Caller(client).String("name").Should().NotEndWith("(suspended)");
        }
        finally
        {
            File.Delete(program);
        }
    }

    // The stack trace's second frame, the routine's caller.
    private static JsonObject Caller(DapTestClient client)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
        trace.Int("totalFrames").Should().Be(2);
        return trace["stackFrames"]?[1]?.AsObject() ?? throw new AssertFailedException("No caller frame.");
    }

    // Sets the CPU's stack pointer, as its registers name it, through the target's machine.
    private static void SetStackPointer(IDebugTarget target, int value)
    {
        object machine = Field(target, "_machine");
        PropertyInfo processor = machine.GetType().GetProperty("Processor") ?? throw new AssertFailedException("No processor.");
        object cpu = processor.GetValue(machine) ?? throw new AssertFailedException("No processor.");
        PropertyInfo registers = cpu.GetType().GetProperty("Registers") ?? throw new AssertFailedException("No registers.");
        object values = registers.GetValue(cpu) ?? throw new AssertFailedException("No registers.");
        PropertyInfo stack = values.GetType().GetProperty("StackPointer")
            ?? values.GetType().GetProperty("SP")
            ?? values.GetType().GetProperty("S")
            ?? throw new AssertFailedException("No stack pointer.");

        stack.SetValue(values, Convert.ChangeType(value, stack.PropertyType, provider: null));
        registers.SetValue(cpu, values);
        target.StackPointer.Should().Be(value);
    }

    private static void Invalidate(object session)
    {
        MethodInfo invalidate = typeof(DebugSession).GetMethod("Invalidate", BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException("No Invalidate method.");

        invalidate.Invoke(session, parameters: null);
    }

    // A private field, of the object's type or a base type.
    private static object Field(object owner, string name)
    {
        for (Type? type = owner.GetType(); type is not null; type = type.BaseType)
        {
            if (type.GetField(name, BindingFlags.Instance | BindingFlags.NonPublic | BindingFlags.DeclaredOnly) is { } field)
            {
                return field.GetValue(owner) ?? throw new AssertFailedException($"{name} is null.");
            }
        }

        throw new AssertFailedException($"No {name} field.");
    }
}
