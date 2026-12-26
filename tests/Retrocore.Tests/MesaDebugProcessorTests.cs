// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Text.Json.Nodes;
using Retrocore.Cpu.Alto;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;
using static Retrocore.Tests.MesaPrograms;

namespace Retrocore.Tests;

/// <summary>
///  Mesa's thread in the debugger: the byte codes as its instructions, its frames and its memory.
/// </summary>
[TestClass]
public class MesaDebugProcessorTests
{
    // The programs' bytes in the debugger's mesa memory.
    private const uint Start = (Code * 2) + FirstByte;
    private const uint Procedure = (Code * 2) + CalleeByte;

    // LI2 LI3 ADD LFC1 POP LI6 LFC1 STOP, a code a byte.
    private const string Calls = "LI2 LI3 ADD LFC1 POP LI6 LFC1";

    /// <summary>
    ///  Mesa stops at each byte code once, in the order they run, with the registers they left.
    /// </summary>
    [TestMethod]
    public void StopsAtEachByteCode()
    {
        MesaDebugProcessor mesa = Launch(Calls, out AltoDebugTarget target);
        target.Processors.Should().Equal(target, mesa);
        mesa.IsWaiting.Should().BeTrue("Mesa hasn't started");
        mesa.CallStack.Frames(mesa.Frame).Should().HaveCount(1);

        uint[] expected =
        [
            Start, Start + 1, Start + 2, Start + 3, Procedure, Procedure + 1, Procedure + 2, Procedure + 3, Start + 4,
            Start + 5, Start + 6, Procedure, Procedure + 1, Procedure + 2, Procedure + 3, Start + 7
        ];

        List<uint> places = [];
        List<string> stacks = [];
        List<uint> frames = [];
        for (int code = 0; code < expected.Length; code++)
        {
            StepCode(mesa);
            mesa.IsWaiting.Should().BeFalse();
            DebugFrame frame = mesa.Frame;
            places.Add(frame.ProgramCounter);
            frames.Add(Register(mesa, frame, "L"));
            stacks.Add(Stack(mesa, frame));
        }

        places.Should().Equal(expected);
        stacks[..5].Should().Equal("", "2", "2 3", "5", "5");
        stacks[^1].Should().Be("5 6 9");
        frames[0].Should().Be(LocalFrame);
        frames[4].Should().Be(CalleeFrame);
        frames[^1].Should().Be(LocalFrame);
        Register(mesa, mesa.Frame, "C").Should().Be(Code);
        Register(mesa, mesa.Frame, "G").Should().Be(GlobalFrame);

        ulong codes = mesa.Boundaries;
        for (int cycle = 0; cycle < 1000; cycle++) { mesa.StepCycle(); }
        mesa.Boundaries.Should().Be(codes, "STOP leaves Mesa");
        mesa.InInstruction.Should().BeTrue();
        target.Reset();
        mesa.IsWaiting.Should().BeTrue();
        mesa.ProgramCounter.Should().Be(0);
    }

    /// <summary>
    ///  The calls in progress are the local frames' links: a caller has the registers it had at its call or, when the
    ///  call wasn't seen, what its frame keeps, with the code after the call.
    /// </summary>
    /// <param name="padding">Codes before the call, which put it at an even or an odd byte.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("LI2 ")]
    public void ListsCallers(string padding)
    {
        MesaDebugProcessor mesa = Launch($"{padding}LI3 LFC1 POP", out _);
        uint call = Start + (uint)(padding.Length / 4) + 1;
        while (mesa.ProgramCounter != Procedure) { StepCode(mesa); }

        DebugFrame[] frames = mesa.CallStack.Frames(mesa.Frame);
        frames.Select(frame => frame.ProgramCounter).Should().Equal(Procedure, call);
        Stack(mesa, frames[1]).Should().EndWith("3");
        mesa.CallStack.Depth().Should().Be(1);

        DebugFrame resumed = mesa.ResumeFrame(LocalFrame);
        resumed.ProgramCounter.Should().Be(call + 1);
        Register(mesa, resumed, "L").Should().Be(LocalFrame);
        Register(mesa, resumed, "G").Should().Be(GlobalFrame);
        Register(mesa, resumed, "C").Should().Be(Code);

        ulong identity = mesa.CallStack.Innermost ?? 0;
        mesa.CallStack.Watch(identity);
        while (mesa.ProgramCounter != call + 1) { StepCode(mesa); }
        mesa.CallStack.Ending(identity).Should().Be(FrameEnding.Returned);
        mesa.CallStack.Depth().Should().Be(0);
        mesa.CallStack.Innermost.Should().BeNull();
        mesa.CallStack.Frames(mesa.Frame).Should().HaveCount(1);
    }

    /// <summary>
    ///  A call made before Mesa was followed can be stepped out of too.
    /// </summary>
    [TestMethod]
    public void TakesUpACallInProgress()
    {
        MesaDebugProcessor mesa = Launch(Calls, out _);
        while (mesa.ProgramCounter != Procedure) { StepCode(mesa); }
        mesa.Forget();
        StepCode(mesa);
        mesa.CallStack.Depth().Should().Be(0);
        mesa.CallStack.Frames(mesa.Frame).Select(frame => frame.ProgramCounter).Should().Equal(Procedure + 1, Start + 4);

        ulong identity = mesa.CallStack.Innermost ?? 0;
        identity.Should().NotBe(0);
        mesa.CallStack.Watch(identity);
        while (mesa.ProgramCounter != Start + 4) { StepCode(mesa); }
        mesa.CallStack.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  An untracked slice keeps Mesa's pause location but not its call history; later steps follow new calls.
    /// </summary>
    [TestMethod]
    public void FreeRunKeepsMesaLocationAndSteppingFollowsNewCalls()
    {
        MesaDebugProcessor expected = Launch(Calls, out AltoDebugTarget stepped);
        while (expected.ProgramCounter != Procedure) { StepCode(expected); }

        MesaDebugProcessor mesa = Launch(Calls, out AltoDebugTarget run);
        run.RunCycles((int)(stepped.CycleCount - run.CycleCount));
        mesa.IsInstructionBoundary.Should().BeTrue();
        mesa.ProgramCounter.Should().Be(expected.ProgramCounter);
        Stack(mesa, mesa.Frame).Should().Be(Stack(expected, expected.Frame));
        mesa.CallStack.Depth().Should().Be(0);
        mesa.CallStack.Frames(mesa.Frame).Should().HaveCount(2, "the caller can be recovered from Mesa's frames");

        StepCode(mesa);
        for (int code = 0; code < 8 && mesa.ProgramCounter != Procedure; code++) { StepCode(mesa); }
        mesa.ProgramCounter.Should().Be(Procedure);
        mesa.CallStack.Depth().Should().Be(1);
    }

    /// <summary>
    ///  A trap's handler that ends with LSTF is freed and starts the procedure of the call that trapped, which is then
    ///  in progress in the handler's place.
    /// </summary>
    [TestMethod]
    public void FollowsACallThatAHandlerMakesAgain()
    {
        const int Frame = 0x1500;
        const int State = 16;

        // The procedure called stands for the handler. Its LSTF loads a state in its frame, whose words 8 to 10 are
        // the stack's depth, the frame to go to and the one to come from; the frame's code is after the LSTF.
        MesaDebugProcessor mesa = Launch("LFC1 POP", out AltoDebugTarget target, $"LSTF {State:X} LI4 RET");

        Span<ushort> memory = target.Machine.Memory.Bank(0);
        memory[CalleeFrame + State + 9] = Frame;
        memory[CalleeFrame + State + 10] = LocalFrame;
        memory[Frame - 1] = FrameSizeIndex;
        memory[Frame] = GlobalFrame;
        memory[Frame + 1] = (CalleeByte / 2) + 1;
        memory[Frame + 2] = LocalFrame;

        while (mesa.ProgramCounter != Procedure) { StepCode(mesa); }
        ulong handler = mesa.CallStack.Innermost ?? 0;
        StepCode(mesa);
        mesa.ProgramCounter.Should().Be(Procedure + 2);
        Register(mesa, mesa.Frame, "L").Should().Be(Frame);
        mesa.CallStack.Ending(handler).Should().Be(FrameEnding.Lost);
        mesa.CallStack.Depth().Should().Be(1);
        mesa.CallStack.TrackedSince(handler).Should().BeTrue("a step over the call isn't done");
        mesa.CallStack.Frames(mesa.Frame).Select(frame => frame.ProgramCounter).Should().Equal(Procedure + 2, Start);
        StepCode(mesa);
        StepCode(mesa);
        mesa.ProgramCounter.Should().Be(Start + 1);
        mesa.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A signal caught some calls back ends every call it passes.
    /// </summary>
    [TestMethod]
    public void EndsTheCallsASignalUnwinds()
    {
        const int Inner = 0x1500;
        MesaDebugProcessor mesa = Launch("LI1", out AltoDebugTarget target);
        Span<ushort> memory = target.Machine.Memory.Bank(0);
        memory[CalleeFrame + 2] = LocalFrame;
        memory[Inner + 2] = CalleeFrame;
        MesaCallStack calls = new(mesa);
        calls.Complete(At(LocalFrame), At(CalleeFrame), code: 0);
        ulong inner = calls.Next;
        calls.Complete(At(CalleeFrame), At(Inner), code: 0);
        calls.Watch(inner);
        calls.Depth().Should().Be(2);
        calls.Complete(At(Inner), At(LocalFrame), code: 0);
        calls.Depth().Should().Be(0);
        calls.TrackedSince(inner).Should().BeFalse();
        calls.Ending(inner).Should().Be(FrameEnding.Lost);

        DebugFrame At(int localFrame)
        {
            DebugFrame frame = new();
            frame[mesa.Registers.IndexOf("L")] = (uint)localFrame;
            return frame;
        }
    }

    /// <summary>
    ///  Mesa hasn't started again after a boot, whoever asks for it.
    /// </summary>
    [TestMethod]
    public void ForgetsAtABoot()
    {
        MesaDebugProcessor mesa = Launch(Calls, out AltoDebugTarget target);
        StepCode(mesa);
        mesa.IsWaiting.Should().BeFalse();
        target.Machine.Boot();
        mesa.StepCycle();
        mesa.IsWaiting.Should().BeTrue();
        mesa.ProgramCounter.Should().Be(0);
    }

    /// <summary>
    ///  A code at an odd byte has its operand in the next word, though only that word's first byte is asked for.
    /// </summary>
    [TestMethod]
    public void DisassemblesAcrossWords()
    {
        MesaDebugProcessor mesa = Launch("LI1 LIB 7", out _);
        ((IDebugDisassembly)mesa).Disassemble(Start + 1, available: 2).Should().Be((2, "LIB 7"));
    }

    /// <summary>
    ///  The debugger's requests work on Mesa's thread: a breakpoint in its memory stops there, a step over runs the
    ///  procedure it calls, one in stops at its first code and one out after the call; the Disassembly view has the byte
    ///  codes, with a jump's target as an address.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void StepsOnItsThread()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = "alto", ["stopOnEntry"] = true, ["speed"] = "max" });
        client.Request("configurationDone", []);
        client.Event("stopped");
        AltoDebugTarget target = SessionField("_target").GetValue(client.Session) as AltoDebugTarget
            ?? throw new AssertFailedException("The Alto is launched.");

        Load(target.Machine, $"{Calls} LI5 JB 2 LI1 LI2");
        int thread = (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Single(entry => entry.String("name") == "Mesa")
            .Int("id") ?? 0;

        JsonObject set = client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"mesa:0x{Start + 3:X5}" })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue(set.ToJsonString());
        client.Request("continue", new() { ["threadId"] = 1 });
        JsonObject stop = client.Event("stopped");
        stop.String("reason").Should().Be("instruction breakpoint");
        stop.Int("threadId").Should().Be(thread);
        Places().Should().Equal(Place(Start + 3));

        Step("next").Should().Equal(Place(Start + 4));
        Step("next");
        Step("stepIn").Should().Equal(Place(Start + 6));
        Step("stepIn").Should().Equal(Place(Procedure), Place(Start + 6));
        Step("stepIn").Should().Equal(Place(Procedure + 1), Place(Start + 6));
        Step("stepOut").Should().Equal(Place(Start + 7));

        JsonArray rows = client.Request("disassemble", new()
        {
            ["memoryReference"] = Place(Start + 6),
            ["instructionCount"] = 4
        })["instructions"] as JsonArray ?? [];

        rows.Select(row => row?["instruction"]?.GetValue<string>())
            .Should().Equal("LFC1", "LI5", $"JB ${Start + 11:X5}", "LI1");

        rows[2]?["address"]?.GetValue<string>().Should().Be(Place(Start + 8));
        rows[2]?["instructionBytes"]?.GetValue<string>().Should().Be("88 02");

        // Its bank is wider than 64K, and read past it too.
        JsonObject bank = (client.Request("retro/memoryBanks", [])["banks"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Single(entry => entry.String("name") == "mesa");

        bank.Int("addressDigits").Should().Be(5);
        bank.Int("size").Should().Be(0x80000);
        bank.String("reads").Should().Be("$00000-$7FFFF");
        target.Machine.Memory.Bank(3)[0x1000] = 0x5678;
        client.Request("readMemory", new() { ["memoryReference"] = "mesa:0x62000", ["count"] = 2 })
            .String("data").Should().Be(Convert.ToBase64String([0x78, 0x56]));

        client.Request("evaluate", new() { ["expression"] = "[mesa:$62001]", ["context"] = "watch" })
            .String("result").Should().Contain("56");

        JsonObject watch = client.Request("dataBreakpointInfo", new()
        {
            ["name"] = "mesa:0x62000",
            ["asAddress"] = true
        });

        watch["dataId"].Should().BeNull("the debugger isn't told of Mesa's reads and writes");
        watch.String("description").Should().Contain("mesa");

        static string Place(uint address) => $"mesa:0x{address:X5}";

        string[] Step(string request)
        {
            client.Request(request, new() { ["threadId"] = thread });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("step", stopped.ToJsonString());
            stopped.Int("threadId").Should().Be(thread);
            return Places();
        }

        string[] Places() =>
        [
            .. (client.Request("stackTrace", new() { ["threadId"] = thread })["stackFrames"] as JsonArray ?? [])
                .Select(frame => frame?["instructionPointerReference"]?.GetValue<string>() ?? "")
        ];
    }

    /// <summary>
    ///  The emulated instruction that starts Mesa lasts as long as Mesa runs, however long that is: a run with a
    ///  breakpoint set goes on until it is paused.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void RunsWithinOneInstruction()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = "alto", ["stopOnEntry"] = true, ["speed"] = "max" });
        client.Request("configurationDone", []);
        client.Event("stopped");
        AltoDebugTarget target = SessionField("_target").GetValue(client.Session) as AltoDebugTarget
            ?? throw new AssertFailedException("The Alto is launched.");

        // JB's distance counts from its last byte, so FFh is itself.
        Load(target.Machine, "JB FF");
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"mesa:0x{Start + 2:X5}" })
        });

        client.Request("continue", new() { ["threadId"] = 1 });
        ulong past = target.Machine.Engine.Cycles + (2 * (ulong)target.InstructionSteps);
        SpinWait.SpinUntil(() => target.Machine.Engine.Cycles > past, millisecondsTimeout: 30_000).Should().BeTrue();
        client.Request("pause", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("pause");
        target.Mesa.Boundaries.Should().BeGreaterThan(1000);
    }

    /// <summary>
    ///  Mesa's memory is each word's right half and then its left, in all four banks.
    /// </summary>
    [TestMethod]
    public void OrdersBytesAsMesaDoes()
    {
        MesaDebugProcessor mesa = Launch("LI1", out AltoDebugTarget target);
        mesa.Bank.AddressBits.Should().Be(19);
        AltoMemory memory = target.Machine.Memory;
        memory.Bank(0)[0x1000] = 0x1234;
        memory.Bank(3)[0x1000] = 0x5678;
        const uint High = (3 << 17) | 0x2000;
        mesa.Bank.Read(0x2000).Should().Be(0x34);
        mesa.Bank.Read(0x2001).Should().Be(0x12);
        mesa.Bank.Read(High).Should().Be(0x78);
        mesa.Bank.Read(High + 1).Should().Be(0x56);
        mesa.Bank.Read(1 << 19).Should().BeNull();

        mesa.Bank.Write(0x2001, 0xAB).Should().BeTrue();
        mesa.Bank.Write(High, 0xCD).Should().BeTrue();
        memory.Bank(0)[0x1000].Should().Be(0xAB34);
        memory.Bank(3)[0x1000].Should().Be(0x56CD);
    }

    /// <summary>
    ///  Mesa is followed the same way when its microcode is in the control RAM, where a program put it. The microcode
    ///  for the 1K RAM reads the code from the primary bank, whatever the other bank is.
    /// </summary>
    [TestMethod]
    public void FollowsTheControlRam()
    {
        AltoMachine alto = new(controlStore: AltoControlStoreConfiguration.OneKRam);
        AltoDebugTarget target = new(alto);
        PutInControlRam(alto);
        target.Processors.Should().Equal(target, target.Mesa);
        target.Mesa.IsWaiting.Should().BeTrue("Mesa hasn't started");

        Load(alto, "LI2 LI3 ADD");
        List<uint> places = [];
        for (int code = 0; code < 4; code++)
        {
            StepCode(target.Mesa);
            places.Add(target.Mesa.ProgramCounter);

            // Another alternate bank than the primary, which ROM1's microcode set to 0 as it started.
            alto.Memory.Write(AltoTasks.Emulator, AltoMemory.BankRegisters + AltoTasks.Emulator, extended: false, value: 3);
        }

        alto.Engine.InstructionBank.Should().Be(AltoMicrocodeBank.Ram0);
        places.Should().Equal(Start, Start + 1, Start + 2, Start + 3);
        Stack(target.Mesa, target.Mesa.Frame).Should().Be("5");
    }

    private static MesaDebugProcessor Launch(
        string program,
        out AltoDebugTarget target,
        string procedure = "LI4 LI5 ADD RET")
    {
        target = new(Load(program, procedure));
        return target.Mesa;
    }

    // Runs to the next byte code's start.
    private static void StepCode(MesaDebugProcessor mesa)
    {
        for (int cycle = 0; cycle < 10_000; cycle++)
        {
            if (mesa.StepCycle())
            {
                mesa.IsInstructionBoundary.Should().BeTrue();
                return;
            }
        }

        throw new AssertFailedException($"No byte code starts after {mesa.ProgramCounter:X5}.");
    }

    private static uint Register(MesaDebugProcessor mesa, DebugFrame frame, string name) =>
        (uint)(mesa.Registers.Value(frame, name) ?? throw new AssertFailedException($"No register {name}."));

    // The words on the evaluation stack, its bottom first.
    private static string Stack(MesaDebugProcessor mesa, DebugFrame frame) =>
        string.Join(' ', Enumerable.Range(0, (int)Register(mesa, frame, "SP")).Select(word => $"{Register(mesa, frame, $"S{word}"):X}"));

    private static FieldInfo SessionField(string name) =>
        typeof(DebugSession).GetField(name, BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException($"No debugger field named {name}.");
}
