// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The debugger follows what each CPU ran from the bytes it fetched and whether it was taking an interrupt, not from
///  memory read afterwards: an interrupt before an instruction is not that instruction, a mode 0 device's opcode runs
///  as supplied, and an instruction that rewrites its own opcode is judged as it ran.
/// </summary>
[TestClass]
public class StepInstructionTests
{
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
        stepper.CallStack.ReturnTarget().Should().Be(((uint)0x0200, 0x8000));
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
        stepper.CallStack.ReturnTarget().Should().Be(((uint)0x0100, 0x7FFE));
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
            stepper.CallStack.ReturnTarget().Should().Be(((uint)(opcode == 0xCD ? 0x0003 : 0x0001), 0x8000));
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
            stepper.CallStack.ReturnTarget().Should().Be(((uint)returned, 0x8000));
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
            stepper.CallStack.ReturnTarget().Should().Be(((uint)returned, 0x8000));
        }
    }

    /// <summary>
    ///  A real extended SP load is still a load if the opcode's memory changes after it was fetched: it moves SP above
    ///  the caller, which is suspended rather than popped.
    /// </summary>
    [TestMethod]
    public void Z80FetchedStackLoadSuspendsItsCallerAfterMemoryChanges()
    {
        Z80TestBus bus = new();
        bus.Memory[0] = 0xCD;
        bus.Memory[1] = 0x79;
        bus.Memory[2] = 0x01;
        byte[] code = [0xDD, 0xFD, 0xED, 0x7B, 0x00, 0x04];
        code.CopyTo(bus.Memory, 0x0179);
        bus.Memory[0x0400] = 0x00;
        bus.Memory[0x0401] = 0x90;
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Registers = cpu.Registers with { SP = 0x8000 };
        Z80Stepper<Z80TestCore> stepper = new(new(cpu), bus);
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        stepper.CallStack.Depth().Should().Be(1);

        do { stepper.Step(); } while (cpu.Registers.PC != 0x017D);
        bus.Memory[0x017B] = 0x00;
        do { stepper.Step(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.SP.Should().Be(0x9000);
        stepper.CallStack.Depth().Should().Be(1);
        stepper.CallStack.IsSuspended(1).Should().BeTrue();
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
        SoftCardDebugProcessor target = host.Processors.ElementAtOrDefault(1) as SoftCardDebugProcessor
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0xFE00, [0xE5]); // PUSH HL
        target.Load(0x0066, [0xED, 0x45]); // RETN
        card.TakeBus();
        card.Processor.Registers = card.Processor.Registers with { PC = 0xFE00, SP = 0xFD00 };
        target.Begin();
        card.Processor.Signals = Z80Signals.NonMaskableInterrupt;
        for (int step = 0; step < 100 && target.CallStack.Depth() == 0; step++)
        {
            if (hostSteps) { host.Processor.StepCycle(); }
            else { target.StepCycle(); }
        }

        target.CallStack.Depth().Should().Be(1);
        target.CallStack.ReturnTarget().Should().Be(((uint)0xFE00, 0xFD00));
        card.Processor.Signals = Z80Signals.None;
        for (int step = 0; step < 100 && target.CallStack.Depth() != 0; step++)
        {
            if (hostSteps) { host.Processor.StepCycle(); }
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
        SoftCardDebugProcessor target = host.Processors.ElementAtOrDefault(1) as SoftCardDebugProcessor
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
            if (cycle.Operation == BusOperation.InterruptAcknowledge) { acknowledged = (byte)cycle.Value; }
        }
        while (card.Processor.CycleCount == start || !card.Processor.IsInstructionBoundary);

        acknowledged.Should().Be((byte)opcode);
        card.Processor.Registers.SP.Should().Be(0xFCFE);
        target.Peek(0xFCFE).Should().Be(0x00);
        target.Peek(0xFCFF).Should().Be(0xFE);
        target.CallStack.Depth().Should().Be(frames);
        if (frames != 0) { target.CallStack.ReturnTarget().Should().Be(((uint)0xFE00, 0xFD00)); }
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
    ///  Repeated wait steps keep the caller, even when the next instruction would replace the stack: stepping into the wait
    ///  stops there, and steps that start in it, with nothing to end it, pause at their budget.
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

            // Nothing ends the wait, so each step runs to its budget, still at the wait, and the wait's refresh fetches
            // of the stack load after it do not run it.
            client.Request("stepIn", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("pause");
            client.Request("stackTrace", new() { ["threadId"] = thread }).Int("totalFrames").Should().Be(2);

            client.Request("stepOut", new() { ["threadId"] = thread, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("pause");
            client.Request("stackTrace", new() { ["threadId"] = thread }).Int("totalFrames").Should().Be(2);
        }
        finally
        {
            File.Delete(program);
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
        stepper.CallStack.ReturnTarget().Should().Be(((uint)0x0003, 0x8000));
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
        SoftCardDebugProcessor target = host.Processors.ElementAtOrDefault(1) as SoftCardDebugProcessor
            ?? throw new AssertFailedException("No SoftCard target.");

        target.Load(0xFE00, [0xCD, 0x79, 0xFE]);
        target.Load(0xFE79, [0x3E, 0xED, 0x32, 0x7B, 0xFE, 0x76]);
        card.TakeBus();
        card.Processor.Registers = card.Processor.Registers with { PC = 0xFE00, SP = 0xFD00 };
        target.Begin();
        for (int step = 0; step < 200 && !card.Processor.IsWaiting; step++)
        {
            if (hostSteps) { host.Processor.StepCycle(); }
            else { target.StepCycle(); }
        }

        card.Processor.IsWaiting.Should().BeTrue();
        target.Peek(0xFE7B).Should().Be(0xED);
        target.CallStack.Depth().Should().Be(1);
        target.CallStack.ReturnTarget().Should().Be(((uint)0xFE03, 0xFD00));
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
    ///  A prefixed SP load is a load, whether its first prefix came from memory or an IM 0 device: it moves SP above the
    ///  caller, which is suspended rather than popped.
    /// </summary>
    /// <param name="interrupt">Whether an interrupt supplies the first prefix.</param>
    /// <param name="indirect">Whether SP is loaded from memory rather than IY.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void Z80PrefixedStackLoadsSuspendOldCalls(bool interrupt, bool indirect)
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
        stepper.CallStack.Depth().Should().Be(1);
        stepper.CallStack.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  An IM 0 stack-pointer load is a load even when its opcode comes from the interrupting device: it moves SP above
    ///  the caller, which is suspended rather than popped.
    /// </summary>
    /// <param name="prefix">Whether the device supplies the IY prefix instead of the immediate-load opcode.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void Z80ModeZeroStackLoadSuspendsTheOldCalls(bool prefix)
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
        stepper.CallStack.Depth().Should().Be(1);
        stepper.CallStack.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  A push that overwrites its own opcode is judged as the push that ran, not as the opcode it wrote there, and
    ///  keeps the caller.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6809StackPushCanOverwriteItsOwnOpcode()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x19];
            byte[] start = [0x10, 0xCE, 0x02, 0x22, 0x86, 0x32, 0xBD, 0x02, 0x10, 0x12];
            byte[] routine = [0x32, 0x73, 0x34, 0x02, 0x35, 0x02, 0x32, 0x6D, 0x39];
            start.CopyTo(code, 0); // LDS #$0222; LDA #$32; JSR $0210; NOP
            routine.CopyTo(code, 0x10); // LEAS -13,S; PSHS A; PULS A; LEAS 13,S; RTS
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
            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0209");
        }
        finally
        {
            File.Delete(program);
        }
    }
}
