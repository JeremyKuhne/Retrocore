// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The calls of the Alto's emulated instructions, in programs that call as BCPL's do (<i>Alto Operating System
///  Reference Manual</i>, section 4.8).
/// </summary>
[TestClass]
public class AltoCallStackTests
{
    private const int Active = 0x12B;
    private const int InterruptVector = 0x141;

    // The runtime's vectors in page 0, GETFRAME and RETURN, and a switch that goes on as many words past the call as
    // the word after it says.
    private const string Runtime = """
        .LOC 350
                switch
        .LOC 366
                return
        .LOC 370
                getframe
        .LOC 2000
        getframe: STA 3 from
                LDA 1 0,3
                STA 2 caller
                MOV 2 3
                SUB 1 3
                LDA 1 caller
                STA 1 0,3
                MOV 3 2
                LDA 3 from
                JMP 1,3
        return: LDA 2 0,2
                LDA 3 1,2
                JMP 1,3
        switch: LDA 1 0,3
                ADD 1 3
                JMP 0,3
        from:   0
        caller: 0
        """;

    private const string Procedures = """
        .LOC 1000
        start:  LDA 2 stack
        first:  JSR outer
                1
        halt:   JMP halt
        stack:  4000
        outer:  STA 3 1,2
                JSR @370
                4
        text:   JSR over
                1501
                41000
        over:   MOV 3 0
        second: JSR inner
                0
        after:  JSR @366
        inner:  STA 3 1,2
                JSR @370
                4
        choose: JSR @350
                10
                0
                0
                0
                0
                0
                0
                0
        chosen: JSR past
                1501
                41000
        past:   MOV 3 1
                JSR kept
                1501
                41103
        kept:   STA 3 3,2
                JSR @366
        """;

    /// <summary>
    ///  A procedure's callers are on the stack until it returns, past the word after the call. A <c>JSR</c> over a
    ///  string and the runtime's switch are no calls of the program's.
    /// </summary>
    [TestMethod]
    public void FollowsProcedures()
    {
        AltoDebugTarget target = Start(Procedures, out AltoEmulatorAssembly assembly);
        Callers("first").Should().BeEmpty();
        Callers("outer").Should().Equal("first");
        Callers("text").Should().Equal("first");
        Callers("over").Should().Equal("first");
        Callers("second").Should().Equal("first");
        Callers("getframe").Should().HaveCount(3);
        Callers("choose").Should().Equal("second", "first");
        Callers("switch").Should().Equal("choose", "second", "first");
        Callers("chosen").Should().Equal("second", "first");
        Callers("past").Should().Equal("second", "first");
        Callers("kept").Should().Equal("second", "first");
        Callers("after").Should().Equal("first");
        Callers("halt").Should().BeEmpty();

        string[] Callers(string label) => CallersAt(target, assembly, label);
    }

    /// <summary>
    ///  A caller's frame has its registers at the call.
    /// </summary>
    [TestMethod]
    public void KeepsTheCallersRegisters()
    {
        AltoDebugTarget target = Start(Procedures, out AltoEmulatorAssembly assembly);
        RunTo(target, assembly, "choose");
        DebugFrame[] frames = target.CallStack.Frames(target.Frame);
        target.Registers.Value(frames[0], "AC2").Should().Be(0x800 - 8);
        target.Registers.Value(frames[1], "AC2").Should().Be(0x800 - 4);
        target.Registers.Value(frames[1], "PC").Should().Be(assembly.Labels["second"]);
        target.Registers.Value(frames[2], "AC2").Should().Be(0x800);
        target.CallStack.ReturnTarget().Should().Be(((uint)(assembly.Labels["second"] + 1) * 2, 0));
    }

    /// <summary>
    ///  A recursive procedure has a frame for each level, though its returns land in code that each level runs: on the
    ///  way around the call to itself, and a few words past the return of a level that ended.
    /// </summary>
    /// <param name="ending">What a level runs that doesn't call itself.</param>
    [TestMethod]
    [DataRow("JMP next")]
    [DataRow("JSR @366")]
    public void FollowsRecursion(string ending)
    {
        AltoDebugTarget target = Start($"""
            .LOC 1000
            start:  LDA 2 stack
            first:  JSR walk
                    1
            halt:   JMP halt
            stack:  4000
            count:  3
            walk:   STA 3 1,2
                    JSR @370
                    4
            test:   DSZ count
                    JMP more
                    {ending}
            more:   JSR walk
                    1
            next:   JMP leave
            leave:  JSR @366
            """, out AltoEmulatorAssembly assembly);

        for (int level = 0; level < 3; level++)
        {
            CallersAt(target, assembly, "test").Should().Equal([.. Enumerable.Repeat("more", level), "first"]);
            StepInstruction(target);
        }

        for (int level = ending == "JMP next" ? 2 : 1; level >= 0; level--)
        {
            CallersAt(target, assembly, "leave").Should().Equal([.. Enumerable.Repeat("more", level), "first"]);
            StepInstruction(target);
        }

        CallersAt(target, assembly, "halt").Should().BeEmpty();
    }

    /// <summary>
    ///  Calls in assembly: <c>JSRII</c> and <c>JSRIS</c>, a routine that loops near the word after its call, one that
    ///  returns with AC2 changed, and one that moves the caller's stack frame but returns by AC3.
    /// </summary>
    [TestMethod]
    public void FollowsAssembly()
    {
        AltoDebugTarget target = Start("""
            .LOC 1000
            start:  LDA 2 stack
            first:  JSR loops
                    0
            loops:  DSZ count
                    JMP loops
            ended:  LDA 2 stack
            second: JSRII pointer
            third:  JSRIS 0
            fourth: JSR moves
            halt:   JMP halt
            pointer: atPointer
            atPointer: plain
            plain:  LDA 2 atStack
                    JMP 0,3
            stack:  4000
            atStack: 3777
            count:  3
            moves:  STA 3 link
            fifth:  JSR plain
            moved:  LDA 3 link
            sixth:  JSR inner
                    0
            inner:  LDA 2 stack
                    LDA 3 link
            seventh: JMP 0,3
            link:   0
            .LOC 3777
                    atPointer
            """, out AltoEmulatorAssembly assembly);

        Callers("loops").Should().Equal("first");
        for (int count = 0; count < 4; count++) { StepInstruction(target); }
        Callers("loops").Should().Equal("first");
        Callers("second").Should().Equal("first");
        Callers("plain").Should().Equal("second", "first");
        Callers("third").Should().Equal("first");
        Callers("plain").Should().Equal("third", "first");
        Callers("fourth").Should().Equal("first");
        Callers("moves").Should().Equal("fourth", "first");
        Callers("plain").Should().Equal("fifth", "fourth", "first");
        Callers("moved").Should().Equal("fourth", "first");
        Callers("seventh").Should().Equal("sixth", "fourth", "first");
        Callers("halt").Should().Equal("first");

        string[] Callers(string label) => CallersAt(target, assembly, label);
    }

    /// <summary>
    ///  A <c>JSR</c> to the next word, for its address, and one through AC3 over a string are no calls,
    ///  but a procedure after what looks like a string is one.
    /// </summary>
    [TestMethod]
    public void TellsDataFromCalls()
    {
        AltoDebugTarget target = Start("""
            .LOC 1000
            start:  LDA 2 stack
                    JSR .+1
            next:   LDA 3 far
                    JSR 0,3
                    100101
            .LOC 1105
            text:   MOV 3 0
                    LDA 3 back
            leave:  JMP 0,3
            back:   last
            far:    text
            stack:  4000
            last:   JSR routine
                    1501
                    41000
            routine: STA 3 1,2
            """, out AltoEmulatorAssembly assembly);

        CallersAt(target, assembly, "next").Should().BeEmpty();
        CallersAt(target, assembly, "text").Should().BeEmpty();
        CallersAt(target, assembly, "leave").Should().BeEmpty();
        CallersAt(target, assembly, "routine").Should().Equal("last");
    }

    /// <summary>
    ///  An interrupt that waited while interrupts were off is taken by <c>EIR</c> itself, and the handler's <c>BRI</c>
    ///  goes to the instruction after it. One handler's <c>BRI</c> to another keeps the interrupt, whether
    ///  <c>INTVEC</c> has the other or not, and an interrupt taken by a <c>BRI</c> loses the calls that were left.
    /// </summary>
    [TestMethod]
    public void FollowsInterruptsAsTheyTurnOn()
    {
        AltoDebugTarget target = Start("""
            .LOC 1000
            start:  DIR
            off:    MOV 0 0
                    EIR
            on:     MOV 0 0
            halt:   JMP halt
            handler: JSR work
                    0
            work:   LDA 0 @saved
                    STA 0 resume
                    LDA 0 next
                    STA 0 @saved
            chain:  BRI
            other:  DIR
                    LDA 0 resume
                    STA 0 @saved
            enable: BRI
            second: MOV 0 0
            leave:  BRI
            saved:  500
            next:   other
            resume: 0
            """, out AltoEmulatorAssembly assembly);

        AltoMemory memory = target.Machine.Memory;
        memory.Bank(0)[Active] = 1;
        memory.Bank(0).Slice(InterruptVector, 15).Fill((ushort)assembly.Labels["handler"]);
        memory.Bank(0)[InterruptVector + 1] = (ushort)assembly.Labels["second"];
        RunTo(target, assembly, "off");
        target.Machine.Engine.R[4] |= 1;
        CallersAt(target, assembly, "handler").Should().Equal("on");
        target.CallStack.IsInterrupted(1).Should().BeTrue();
        CallersAt(target, assembly, "chain").Should().Equal("handler", "on");
        CallersAt(target, assembly, "other").Should().Equal("handler", "on");
        RunTo(target, assembly, "enable");
        memory.Bank(0)[Active] = 3;
        target.Machine.Engine.R[4] |= 2;
        CallersAt(target, assembly, "second").Should().Equal("on");
        target.CallStack.InInterrupt().Should().BeTrue();
        CallersAt(target, assembly, "on").Should().BeEmpty();
        target.CallStack.InInterrupt().Should().BeFalse();
    }

    /// <summary>
    ///  A return past the innermost procedure to an outer one's caller loses the calls between, and so does a call made
    ///  again by a program that never came back to it.
    /// </summary>
    [TestMethod]
    public void LosesAbandonedCalls()
    {
        AltoDebugTarget target = Start("""
            .LOC 1000
            start:  LDA 2 stack
            first:  JSR outer
                    1
            again:  JSR away
            stack:  4000
            away:   JMP again
            outer:  STA 3 1,2
                    JSR @370
                    4
            second: JSR inner
                    0
            inner:  STA 3 1,2
                    JSR @370
                    4
            quit:   LDA 2 0,2
                    JSR @366
            """, out AltoEmulatorAssembly assembly);

        RunTo(target, assembly, "quit");
        IDebugCallStack calls = target.CallStack;
        ulong inner = calls.Innermost ?? throw new AssertFailedException("The inner procedure was called.");
        calls.Depth().Should().Be(2);
        calls.Watch(inner);
        calls.Ending(inner).Should().BeNull();
        CallersAt(target, assembly, "again").Should().BeEmpty();
        calls.Ending(inner).Should().Be(FrameEnding.Lost);

        for (int count = 0; count < 5; count++)
        {
            CallersAt(target, assembly, "away").Should().Equal("again");
            StepInstruction(target);
        }
    }

    /// <summary>
    ///  An interrupt's handler has the interrupted program below it, with the calls it makes above, until <c>BRI</c>
    ///  goes back. A channel that isn't active takes none.
    /// </summary>
    [TestMethod]
    public void FollowsInterrupts()
    {
        AltoDebugTarget target = Start("""
            .LOC 1000
            start:  LDA 2 stack
            first:  JSR routine
            halt:   JMP halt
            stack:  4000
            routine: MOV 0 0
            here:   MOV 1 1
                    JMP 0,3
            handler: STA 3 link
            call:   JSR @350
                    340
            back:   LDA 3 link
            leave:  BRI
            link:   0
            .LOC 1351
            work:   JMP @where
            where:  back
            """, out AltoEmulatorAssembly assembly);

        AltoMemory memory = target.Machine.Memory;
        memory.Bank(0).Slice(InterruptVector, 15).Fill((ushort)assembly.Labels["handler"]);
        RunTo(target, assembly, "here");
        IDebugCallStack calls = target.CallStack;

        // The channel isn't active, so the program goes on.
        target.Machine.Engine.R[4] = 1;
        StepInstruction(target);
        CallersAt(target, assembly, "here").Should().Equal("first");
        calls.InInterrupt().Should().BeFalse();

        memory.Bank(0)[Active] = 1;
        target.Machine.Engine.R[4] = 1;

        CallersAt(target, assembly, "handler").Should().Equal("here", "first");
        calls.InInterrupt().Should().BeTrue();
        calls.IsInterrupted(1).Should().BeTrue();
        calls.IsInterrupted(2).Should().BeFalse();
        calls.ReturnTarget().Should().Be(((uint)assembly.Labels["here"] * 2, 0));
        CallersAt(target, assembly, "switch").Should().Equal("call", "here", "first");
        CallersAt(target, assembly, "leave").Should().EndWith(["here", "first"]);
        CallersAt(target, assembly, "here").Should().Equal("first");
        calls.InInterrupt().Should().BeFalse();
        CallersAt(target, assembly, "halt").Should().BeEmpty();
    }

    /// <summary>
    ///  A reset and a boot by anyone forget the calls.
    /// </summary>
    [TestMethod]
    public void ForgetsAtABoot()
    {
        AltoDebugTarget target = Start(Procedures, out AltoEmulatorAssembly assembly);
        RunTo(target, assembly, "choose");
        target.CallStack.Depth().Should().Be(2);
        while (target.IsInstructionBoundary) { target.StepCycle(); }
        target.Machine.Boot();
        while (!target.IsInstructionBoundary) { target.StepCycle(); }
        target.CallStack.Depth().Should().Be(0);

        target = Start(Procedures, out assembly);
        RunTo(target, assembly, "choose");
        target.Reset();
        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  Through the debugger: the callers are in the stack trace, a step over runs a procedure, and one out ends where
    ///  the procedure returns.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void StepsOverAndOut()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = "alto", ["stopOnEntry"] = true, ["speed"] = "max" });
        client.Request("configurationDone", []);
        client.Event("stopped");
        FieldInfo field = typeof(DebugSession).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException("The session has a target.");

        AltoDebugTarget target = field.GetValue(client.Session) as AltoDebugTarget
            ?? throw new AssertFailedException("The Alto is launched.");

        AltoEmulatorAssembly assembly = Load(target.Machine, Procedures);
        Step("stepIn").Should().Equal("first");
        Step("stepIn").Should().Equal("outer", "first");
        for (int count = 0; count < 100 && Places()[0] != "second"; count++) { Step("next"); }
        Places().Should().Equal("second", "first");
        Step("next").Should().Equal("after", "first");

        Load(target.Machine, Procedures);
        Step("stepIn");
        Step("stepIn").Should().Equal("outer", "first");
        for (int count = 0; count < 100 && Places()[0] != "second"; count++) { Step("next"); }
        Step("stepIn").Should().Equal("inner", "second", "first");
        Step("stepOut").Should().Equal("after", "first");
        Step("stepOut").Should().Equal("halt");

        string[] Step(string request)
        {
            client.Request(request, new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("step", stopped.ToJsonString());
            return Places();
        }

        string[] Places() =>
        [
            .. (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
                .Select(frame => frame?["instructionPointerReference"]?.GetValue<string>() ?? "")
                .Select(place => Name(assembly, Convert.ToUInt32(place, 16)))
        ];
    }

    private static string[] CallersAt(AltoDebugTarget target, AltoEmulatorAssembly assembly, string label)
    {
        RunTo(target, assembly, label);
        return [.. target.CallStack.Frames(target.Frame).Skip(1).Select(frame => Name(assembly, frame.ProgramCounter))];
    }

    private static string Name(AltoEmulatorAssembly assembly, uint address) =>
        assembly.Labels.FirstOrDefault(label => label.Value * 2 == address).Key ?? $"{address / 2:X4}";

    private static void RunTo(AltoDebugTarget target, AltoEmulatorAssembly assembly, string label)
    {
        for (int count = 0; count < 200; count++)
        {
            if (target.ProgramCounter == assembly.Labels[label] * 2) { return; }
            StepInstruction(target);
        }

        throw new AssertFailedException($"The program doesn't come to {label}.");
    }

    // Runs to the next instruction's start, past an interrupt's response too.
    private static void StepInstruction(AltoDebugTarget target)
    {
        while (target.IsInstructionBoundary) { target.StepCycle(); }
        for (int cycle = 0; cycle < target.InstructionSteps; cycle++)
        {
            if (target.IsInstructionBoundary) { return; }
            target.StepCycle();
        }

        throw new AssertFailedException("The instruction didn't finish.");
    }

    private static AltoDebugTarget Start(string program, out AltoEmulatorAssembly assembly)
    {
        AltoMachine alto = new();
        assembly = Load(alto, program);
        return new(alto);
    }

    // Places the program and the runtime, and starts the emulator at the program's start, between instructions.
    private static AltoEmulatorAssembly Load(AltoMachine alto, string program)
    {
        AltoEmulatorAssembly assembly = AltoEmulatorAssembler.Assemble($"{program}\n{Runtime}", "test.asm");
        assembly.Succeeded.Should().BeTrue(string.Join("\n", assembly.Diagnostics));
        Span<ushort> memory = alto.Memory.Bank(0);
        for (int address = 0; address < AltoMemory.IoPage; address++)
        {
            if (assembly.Lines[address] != 0) { memory[address] = assembly.Words[address]; }
        }

        alto.Engine.R[6] = (ushort)assembly.Labels["start"];
        alto.Engine.R[4] = 0;
        alto.Engine.Skip = false;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)alto.EmulatorStart);
        return assembly;
    }
}
