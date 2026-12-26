// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The 64 under the debugger, on the ROMs the host chooses (MAME's <c>c64</c> set, or the SDK's build of the same
///  chips): its launch options, the keys that type nothing, its BASIC's source, its errors and screen, the banks the
///  PLA maps, the chips' registers, the joysticks, the drives on its serial bus and what the Machine view says.
/// </summary>
/// <remarks>
///  <para>
///   Sources that build another BASIC are checked only against the dumps. <c>tools/Test-C64Dap.mjs</c> and
///   <c>tools/Test-C64BasicDap.mjs</c> run the target through the debug adapter.
///  </para>
/// </remarks>
[TestClass]
public sealed class C64DebugTargetTests
{
    /// <summary>
    ///  A launch refuses a video standard, chip, kernal or port it does not know, and says where the ROMs go when it
    ///  has none.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatItDoesNotKnow()
    {
        Refuses(new() { ["video"] = "secam" }, "video must be ntsc or pal.");
        Refuses(
            new() { ["vicModel"] = "6569" },
            "vicModel is 6567r8 or 6567r56a with video ntsc, and 6569 with video pal.");

        Refuses(new() { ["vicModel"] = "8562" }, "vicModel must be 6567r8, 6567r56a or 6569.");
        Refuses(new() { ["kernal"] = 4 }, "kernal must be 1, 2 or 3.");
        Refuses(new() { ["sid"] = "6582" }, "sid must be 6581 or 8580.");
        Refuses(new() { ["cia"] = "6526a" }, "cia must be 6526 or 8521.");
        Refuses(new() { ["joystickPort"] = 3 }, "joystickPort must be 1 or 2.");
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-c64-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            string missing = "901226-01.u3 is missing; romDirectory needs MAME's c64 ROM set.";
            Refuses(new() { ["romDirectory"] = empty }, missing);
        }
        finally
        {
            Directory.Delete(empty);
        }

        static void Refuses(JsonObject args, string message)
        {
            args["controllers"] = false;
            Action launch = () => C64DebugTarget.Launch(args).Dispose();
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  Sprite DMA overlapping a bad line can stretch one instruction past 64 cycles. The debugger must wait for
    ///  the VIC-II to release the bus rather than stopping the program on its instruction budget.
    /// </summary>
    /// <param name="video">The video standard.</param>
    /// <param name="vicModel">The VIC-II.</param>
    [TestMethod]
    [DataRow("pal", "6569")]
    [DataRow("ntsc", "6567r8")]
    [DataRow("ntsc", "6567r56a")]
    public void VideoDmaDoesNotExhaustInstructionBudget(string video, string vicModel)
    {
        List<byte> program = [0x00, 0xC0, 0x78];
        Store(0xDC0D, 0x7F);
        Store(0xDD0D, 0x7F);
        Store(0xD011, 0x1B);
        Store(0xD015, 0xFF);
        for (ushort address = 0xD001; address <= 0xD00F; address += 2)
        {
            Store(address, 0x32);
        }

        // Run 32 batches of 256 indexed INCs across several frames with all eight sprites active on bad lines.
        Store(0x2000, 32);
        program.AddRange([0xA2, 0x00, 0xA0, 0x00, 0xFE, 0x00, 0x21, 0x88, 0xD0, 0xFA, 0xCE, 0x00, 0x20, 0xD0, 0xF5]);
        ushort done = (ushort)(0xC000 + program.Count - 2);
        program.AddRange([0x4C, (byte)done, (byte)(done >> 8)]);
        StopAtProgramBreakpoint([.. program], video, vicModel, done);

        void Store(ushort address, byte value) =>
            program.AddRange([0xA9, value, 0x8D, (byte)address, (byte)(address >> 8)]);
    }

    /// <summary>
    ///  Stepping an opcode fetch held by VIC-II DMA waits for the instruction, and still checks its successor.
    /// </summary>
    /// <param name="step">The instruction step request.</param>
    /// <param name="breakpoint">Whether a breakpoint is set at the following instruction.</param>
    [TestMethod]
    [DataRow("stepIn", false)]
    [DataRow("next", false)]
    [DataRow("stepIn", true)]
    [Timeout(30000)]
    public void SteppingAHeldOpcodeFetchExecutesTheInstruction(string step, bool breakpoint)
    {
        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, [0xEA]);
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

            // Enable the display, then loop over a NOP until its opcode fetch coincides with a bad-line hold.
            byte[] code = [0xA9, 0x1B, 0x8D, 0x11, 0xD0, 0xEA, 0x4C, 0x05, 0x20];
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x2000", ["data"] = Convert.ToBase64String(code)
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = "0x2005", ["hitCondition"] = "759"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x2005");

            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            int frame = trace["stackFrames"]?[0]?["id"]?.GetValue<int>() ?? throw new AssertFailedException("No frame.");
            JsonObject scopes = client.Request("scopes", new() { ["frameId"] = frame });
            JsonArray scopeList = scopes["scopes"] as JsonArray ?? throw new AssertFailedException("No scopes.");
            JsonObject chipScope = scopeList.OfType<JsonObject>().Single(scope => scope.String("name") == "Chips");
            JsonObject chips = client.Request("variables", new()
            {
                ["variablesReference"] = chipScope.Int("variablesReference")
            });

            JsonArray chipList = chips["variables"] as JsonArray ?? throw new AssertFailedException("No chips.");
            JsonObject vic = chipList.OfType<JsonObject>().Single(chip => chip.String("name") == "VIC-II");
            vic.String("value").Should().StartWith("line 59, cycle 11;");

            if (breakpoint)
            {
                client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x2006" })
                });
            }

            client.Request(step, new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be(breakpoint ? "instruction breakpoint" : "step");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x2006");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  If a bad line holds the IRQ vector read, the handler's first instruction still sees its breakpoint.
    /// </summary>
    [TestMethod]
    public void VideoDmaPreservesIrqEntryBreakpoint()
    {
        List<byte> program = [0x00, 0xC0, 0x78];
        Store(0xDC0D, 0x7F);
        Store(0xDD0D, 0x7F);
        Store(0xD01A, 0);
        Store(0xD011, 0x1B);
        Store(0x0000, 0x2F);
        Store(0x0001, 0x35);
        Store(0xFFFE, 0x80);
        Store(0xFFFF, 0xC0);
        Store(0xDC0E, 0);
        Store(0xDC04, 44);
        Store(0xDC05, 0);
        program.AddRange([0xAD, 0x0D, 0xDC]);
        Store(0xDC0D, 0x81);

        // Start CIA 1's one-shot on line $32 so the IRQ vector fetch overlaps the bad line at $33.
        program.AddRange([0xAD, 0x12, 0xD0, 0xC9, 0x32, 0xD0, 0xF9]);
        Store(0xDC0E, 0x19);
        program.Add(0x58);
        ushort wait = (ushort)(0xC000 + program.Count - 2);
        program.AddRange([0x4C, (byte)wait, (byte)(wait >> 8)]);
        while (program.Count < 0x82) { program.Add(0xEA); }
        program.AddRange([0xEA, 0x4C, 0x81, 0xC0]);
        StopAtProgramBreakpoint([.. program], "pal", "6569", 0xC080, bootSeconds: 0, fallback: 0xC081);

        void Store(ushort address, byte value) =>
            program.AddRange([0xA9, value, 0x8D, (byte)address, (byte)(address >> 8)]);
    }

    /// <summary>
    ///  VIC-II DMA holds reads but does not stop the 6510 from completing writes.
    /// </summary>
    [TestMethod]
    public void VideoDmaReportsHeldReadsButNotWrites()
    {
        using C64DebugTarget target = Launch(new() { ["video"] = "pal", ["sound"] = "off" });
        target.Load(0xC000, [0x78, 0xA9, 0x1B, 0x8D, 0x11, 0xD0, 0xEE, 0x00, 0x20, 0x4C, 0x06, 0xC0]);
        target.ProgramCounter = 0xC000;

        bool heldRead = false;
        bool dmaWrite = false;
        for (int cycle = 0; cycle < 20_000 && !(heldRead && dmaWrite); cycle++)
        {
            target.StepCycle();
            if (target.Machine.Vic.BusUnavailable && target.LastCycle.Operation == BusOperation.Write)
            {
                target.IsHeld.Should().BeFalse();
                dmaWrite = true;
            }
            else if (target.LastCycle.IsStalled)
            {
                target.IsHeld.Should().BeTrue();
                heldRead = true;
            }
        }

        (heldRead && dmaWrite).Should().BeTrue("the loop must exercise both a stalled read and a write during DMA");
    }

    private static void StopAtProgramBreakpoint(
        byte[] program, string video, string vicModel, ushort address, int bootSeconds = 4, ushort? fallback = null)
    {
        string path = Path.Join(Path.GetTempPath(), $"c64-dma-{Guid.NewGuid():N}.prg");
        try
        {
            File.WriteAllBytes(path, program);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c64",
                ["video"] = video,
                ["vicModel"] = vicModel,
                ["program"] = path,
                ["bootSeconds"] = bootSeconds,
                ["controllers"] = false,
                ["sound"] = "off",
                ["speed"] = "max",
                ["textOnly"] = true,
                ["stopOnEntry"] = true
            });

            JsonArray breakpoints = [new JsonObject { ["name"] = $"ram:${address:X4}" }];
            if (fallback is ushort missed) { breakpoints.Add(new JsonObject { ["name"] = $"ram:${missed:X4}" }); }
            client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = breakpoints });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("function breakpoint", stopped.ToJsonString());
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("result")
                .Should().StartWith($"${address:X4}");
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  The 64's BASIC's dialect is the VIC-20's, with programs from <c>$0801</c>, and the BASIC thread's addresses
    ///  come from the SDK's source of the 64's BASIC, which builds the machine's ROM, for each kernal revision.
    /// </summary>
    [TestMethod]
    public void BasicComesFromItsOwnSource()
    {
        BasicDialect c64 = BasicDialect.C64Basic;
        c64.Keywords.Should().Equal(BasicDialect.Vic20Basic.Keywords);
        c64.Pointers.Should().Be(BasicDialect.Vic20Basic.Pointers);
        c64.DefaultLoadAddress.Should().Be(0x0801);
        c64.InputLimit.Should().Be(80);
        c64.DisplayName.Should().Be("Commodore BASIC 2 (64)");
        c64.Name.Should().Be("cbmbasic");

        foreach (int revision in (int[])[1, 2, 3])
        {
            C64DebugTarget target = Launch(new() { ["kernal"] = revision });
            target.Basic.Should().BeSameAs(c64);
            target.HasBasicSource.Should().BeTrue($"C64/Basic.asm builds BASIC with kernal 901227-0{revision}");
            (target.BasicRom?.Gone ?? 0).Should().Be(0xA7E1, "GONE, where the 64's BASIC starts a statement");
        }
    }

    /// <summary>
    ///  On MAME's dumps, sources that do not build the machine's BASIC give no BASIC thread: another BASIC's, the
    ///  VIC-20's, or none. Without the dumps, which only they can run beside such sources, the test is inconclusive.
    /// </summary>
    [TestMethod]
    public void OtherSourcesGiveNoBasicThread()
    {
        DumpsLaunch(new() { ["sdkRoms"] = Vic20SdkModules.RomDirectory })
            .HasBasicSource.Should().BeFalse("the VIC-20's BASIC, another BASIC, is not the 64's ROM");

        string empty = Path.Join(Path.GetTempPath(), $"retrocore-c64-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            DumpsLaunch(new() { ["sdkRoms"] = empty }).HasBasicSource.Should().BeFalse("no source, no BASIC thread");
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  BASIC's source debugs as two modules over its one assembly: its chip at <c>$A000</c> while the PLA maps BASIC,
    ///  and its part of the kernal's chip from <c>$E000</c> to its end for the kernal's revision while the PLA maps the
    ///  kernal. The kernal's source goes on from there while the PLA maps the kernal, so a copy of either ROM in the
    ///  RAM under it has no source.
    /// </summary>
    [TestMethod]
    public void BasicSourceFollowsTheChipsMapped()
    {
        // With kernal 901227-01, BASIC's part ends at $E4AC, before -02's and -03's patch for PRINT#.
        C64DebugTarget first = Launch(new() { ["kernal"] = 1 });
        DebugInfo early = new();
        first.AddSdkModules(early, directory: null);
        IDebugModule earlyPart = early.Modules[1];
        IDebugModule earlyKernal = early.Modules[2];
        earlyPart.Position(first, 0xE4AC).Should().NotBeNull("BASIC's last byte with kernal 901227-01");
        earlyPart.Position(first, 0xE4AD).Should().BeNull("the kernal's own code");
        earlyKernal.Position(first, 0xE4AC).Should().BeNull("BASIC's code");
        earlyKernal.Position(first, 0xE4AD).Should().NotBeNull("the kernal's own part of the chip, from its source");
        earlyPart.DocumentsAt(first, 0xE4AC).Should().BeTrue("BASIC's part documents its own frames");
        earlyPart.DocumentsAt(first, 0xE4AD).Should().BeFalse("but not the kernal's, past its range");

        C64DebugTarget target = Launch([]);
        target.Boot(3);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Select(module => module.Area)
            .Should().Equal(C64MemoryArea.Basic, C64MemoryArea.Kernal, C64MemoryArea.Kernal);

        ushort gone = (ushort)(target.BasicRom?.Gone ?? 0);
        debug.Position(target, gone).Should().NotBeNull("BASIC is mapped");
        debug.Position(target, 0xE000).Should().NotBeNull("BASIC goes on in the kernal's chip, which is mapped");
        const string patchEnd = "BASIC's last byte with kernal 901227-03, after its PRINT# patch";
        debug.Modules[1].Position(target, 0xE4B6).Should().NotBeNull(patchEnd);
        debug.Modules[1].Position(target, 0xE4B7).Should().BeNull("the kernal's own code");
        const string kernalStart = "the kernal's source, from where BASIC's part ends";
        debug.Modules[2].Position(target, 0xE4B7).Should().NotBeNull(kernalStart);
        debug.Position(target, 0xFF48).Should().NotBeNull("the kernal's IRQ entry, in its source");

        // BASIC copied into the RAM under it, and both ROMs mapped out: the same bytes, but no source.
        C64Bus bus = target.Machine.Bus;
        for (int address = 0xA000; address < 0x10000; address++)
        {
            byte? rom = bus.PeekRom(C64Bank.Basic, (ushort)address) ?? bus.PeekRom(C64Bank.Kernal, (ushort)address);
            if (rom is { } value)
            {
                bus.Load((ushort)address, [value]);
            }
        }

        bus.Write(0x01, 0x34);
        target.Peek(gone).Should().Be(bus.PeekRom(C64Bank.Basic, gone) ?? 0, "RAM holds BASIC's bytes");
        debug.Position(target, gone).Should().BeNull("RAM is mapped, not BASIC");
        debug.Position(target, 0xE000).Should().BeNull("RAM is mapped, not the kernal");
        debug.Position(target, 0xFF48).Should().BeNull("RAM is mapped, not the kernal");
    }

    /// <summary>
    ///  Booted, the screen reads as text through the target's character set, and an error number reads as BASIC's
    ///  message through its table, wherever the PLA maps BASIC.
    /// </summary>
    [TestMethod]
    public void BootedScreenAndErrorsRead()
    {
        C64DebugTarget target = Launch([]);
        target.Boot(3);
        target.ShowsReady.Should().BeTrue();
        Rows().Select(row => row.Trim()).Should().Contain("**** COMMODORE 64 BASIC V2 ****");
        target.DisplayState(running: false)["columns"]?.GetValue<int>().Should().Be(40);
        Machines.ICharacterSet characters = target.CharacterSet
            ?? throw new InvalidOperationException("No character set.");

        characters.Character(0x01).Should().Be('A');
        characters.Character(0x81).Should().Be('A', "reversed characters read as their own");

        // In the lower-case set, as SHIFT with the Commodore key or POKE 53272,23 chooses, the screen reads lower case.
        target.Machine.Bus.Write(0xD018, 0x17);
        Rows().Select(row => row.TrimEnd()).Should().Contain("ready.");

        SetX(11);
        target.BasicError().Message.Should().Be("?SYNTAX ERROR");
        SetX(4);
        target.BasicError().Message.Should().Be("?FILE NOT FOUND ERROR", "the kernal's errors share the table");

        // With RAM mapped over BASIC, the messages are still BASIC's.
        target.Machine.Bus.Write(0x01, 0x36);
        target.ReadArea(0xA000).Should().Be(C64MemoryArea.Ram);
        target.BasicPagedIn.Should().BeFalse();
        target.BasicError().Message.Should().Be("?FILE NOT FOUND ERROR");

        IEnumerable<string> Rows() => (target.DisplayState(running: false)["rows"] as JsonArray ?? [])
            .Select(row => row?.GetValue<string>() ?? "");

        void SetX(byte x)
        {
            ProcessorRegisters registers = target.Machine.Processor.Registers;
            registers.X = x;
            target.Machine.Processor.Registers = registers;
        }
    }

    /// <summary>
    ///  Each bank reads its own bytes wherever the PLA maps them, and the CPU's view, its areas and the Memory view's
    ///  regions follow the 6510's port.
    /// </summary>
    [TestMethod]
    public void BanksFollowThePla()
    {
        C64DebugTarget target = Launch([]);
        target.Boot(3);
        C64Bus bus = target.Machine.Bus;
        Dictionary<string, DebugMemoryBank> banks = target.Banks.ToDictionary(bank => bank.Name);
        banks.Keys.Should().Equal("ram", "basic", "kernal", "char", "io");

        // RAM under BASIC, written through the RAM bank, while BASIC reads at $A000.
        banks["ram"].Poke?.Invoke(0xA000, 0x42).Should().BeTrue();
        banks["ram"].Peek(0xA000).Should().Be(0x42);
        target.Peek(0xA000).Should().Be(0x94, "BASIC's cold-start vector is mapped");
        banks["basic"].Peek(0xA000).Should().Be(0x94);
        banks["basic"].ReadBy(target, 0xA000).Should().BeTrue();
        banks["ram"].ReadBy(target, 0xA000).Should().BeFalse();
        banks["ram"].WrittenBy(target, 0xA000).Should().BeTrue("a write under ROM reaches RAM");
        Region(0xA000).Should().Be("BASIC ROM");
        Region(0xD000).Should().StartWith("I/O");

        // LORAM, HIRAM and CHAREN low: all RAM; the ROMs' banks still read their bytes.
        bus.Write(0x01, 0x30);
        target.ReadArea(0xA000).Should().Be(C64MemoryArea.Ram);
        target.Peek(0xA000).Should().Be(0x42);
        banks["basic"].Peek(0xA000).Should().Be(0x94);
        banks["basic"].ReadBy(target, 0xA000).Should().BeFalse();
        banks["ram"].ReadBy(target, 0xA000).Should().BeTrue();
        Region(0xA000).Should().Be("RAM");
        Region(0xE000).Should().Be("RAM");

        // CHAREN low with the ROMs in: the character ROM at $D000.
        bus.Write(0x01, 0x33);
        target.ReadArea(0xD000).Should().Be(C64MemoryArea.CharacterRom);
        Region(0xD000).Should().Be("Character ROM");
        banks["char"].ReadBy(target, 0xD000).Should().BeTrue();
        banks["io"].Peek(0xD020).Should().NotBeNull("the I/O bank reads the chips whatever is mapped");
        string memory = target.Hardware().Single(row => row.Id == "memory").Value;
        memory.Should().Be("64 KB, with BASIC, the character ROM and the kernal mapped");

        string? Region(ushort address) => DebugRegion.At(target.Regions, address)?.Name;
    }

    /// <summary>
    ///  The Chips scope lists the VIC-II, SID and both CIAs, with the values no read shows: the raster compare, the
    ///  timers' latches and the SID's write-only registers.
    /// </summary>
    [TestMethod]
    public void ChipsShowTheirRegisters()
    {
        C64DebugTarget target = Launch([]);
        target.Boot(3);
        target.Chips.Select(chip => chip.Name).Should().Equal("VIC-II", "SID", "CIA 1", "CIA 2");
        ((IDebugTarget)target).Devices.Chips.Should().BeSameAs(target.Chips, "the device service lists the target's chips");
        C64Bus bus = target.Machine.Bus;
        bus.Write(0xD012, 0x80);
        bus.Write(0xD020, 2);
        bus.Write(0xD400, 0x00);
        bus.Write(0xD401, 0x1D);
        bus.Write(0xD404, 0x11);
        target.RunCycles(2);

        Dictionary<string, string> vic = Registers("VIC-II");
        vic["$D012 Raster (RASTER)"].Should().EndWith(
            "interrupt at line 384",
            "the kernal leaves bit 7 of $D011, the compare's bit 8, set");

        vic["$D020 Border (EXTCOL)"].Should().Be("2 (red)");
        vic["$D018 Memory (VMCSB)"].Should().Contain("screen $0400, characters $1000");
        target.Chips[0].Summary().Should().Contain("text").And.Contain("bank $0000");

        Dictionary<string, string> sid = Registers("SID");
        sid["$D400 Voice 1 (FRELO1-SUREL1)"].Should().StartWith("frequency $1D00").And.Contain("triangle, gate on");

        // The kernal's IRQ timer: CIA 1's timer A, running continuously, its latch a sixtieth of a second.
        Dictionary<string, string> cia1 = Registers("CIA 1");
        cia1["$DC04 Timer A (TIMALO, TIMAHI)"].Should().Contain("latch $4295, running, continuous, counting cycles");
        cia1["$DC0D Interrupts (CIAICR)"].Should().Contain("mask $01: timer A");
        Registers("CIA 2")["VIC-II bank"].Should().StartWith("$0000-$3FFF");

        Dictionary<string, string> Registers(string chip) =>
            target.Chips.Single(each => each.Name == chip).Registers()
                .ToDictionary(register => register.Name, register => register.Value);
    }

    /// <summary>
    ///  The display's keys and a game controller each move a control port's joystick, together.
    /// </summary>
    [TestMethod]
    public void JoysticksTakeKeysAndControllers()
    {
        C64DebugTarget target = Launch([]);
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        JsonObject state = joystick(new() { ["port"] = 2, ["up"] = true, ["fire"] = true });
        state["port2"]?.GetValue<string>().Should().Be("up, fire");
        target.Machine.Bus.Joystick2.Should().Be(CommodoreJoystick.Up | CommodoreJoystick.Fire);

        target.ApplyControllers([new("Pad", 32767, 0, ControllerButtons.None)]);
        target.Machine.Bus.Joystick2.Should().Be(
            CommodoreJoystick.Up | CommodoreJoystick.Fire | CommodoreJoystick.Right,
            "a stick past half way pushes, as the keys do");

        target.ControllerPort = 1;
        target.ApplyControllers([new("Pad", 0, 0, ControllerButtons.Down | ControllerButtons.South)]);
        target.Machine.Bus.Joystick1.Should().Be(CommodoreJoystick.Down | CommodoreJoystick.Fire);
        target.Machine.Bus.Joystick2.Should().Be(CommodoreJoystick.Up | CommodoreJoystick.Fire);

        Action wrong = () => joystick(new() { ["port"] = 3 });
        wrong.Should().Throw<ArgumentException>().WithMessage("port must be 1 or 2.");
    }

    /// <summary>
    ///  Above PETSCII, RESTORE, RUN/STOP with RESTORE, and SHIFT with the Commodore key are held for a tenth of a
    ///  second and let go; nothing above them is a key.
    /// </summary>
    [TestMethod]
    public void KeysThatTypeNothingAreHeldBriefly()
    {
        C64DebugTarget target = Launch([]);
        target.MaximumKey.Should().Be(C64DebugTarget.FreezeKey);
        target.Key(C64DebugTarget.FreezeKey + 1).Should().BeFalse("past the keys the 64 has");
        target.Key(C64DebugTarget.StopRestoreKey).Should().BeTrue();
        CommodoreKeyboard keyboard = target.Machine.Keyboard;
        keyboard.IsPressed(CommodoreKey.Stop).Should().BeTrue();
        keyboard.Restore.Should().BeTrue();
        target.RunCycles((target.ClockHertz / 10) + 1);
        keyboard.IsPressed(CommodoreKey.Stop).Should().BeFalse();
        keyboard.Restore.Should().BeFalse();
    }

    /// <summary>
    ///  A BASIC <c>.prg</c> at <c>$0801</c> is linked where BASIC starts with BASIC's pointers past it; one loaded
    ///  before the kernal has set where BASIC's program starts is refused, not written over page zero.
    /// </summary>
    [TestMethod]
    public void BasicProgramLoadsAtItsStart()
    {
        C64DebugTarget early = Launch([]);
        Action load = () => early.LoadPrg([0x01, 0x08, 0x00, 0x00, 0x00], run: false, entry: null);
        load.Should().Throw<ArgumentException>().WithMessage("*bootSeconds*");

        C64DebugTarget target = Launch([]);
        target.Boot(3);

        // 10 PRINT 42, with a link the file's author left wrong.
        byte[] prg = [0x01, 0x08, 0xFF, 0xFF, 0x0A, 0x00, 0x99, 0x20, 0x34, 0x32, 0x00, 0x00, 0x00];
        target.LoadPrg(prg, run: false, entry: null);
        target.Peek(0x0801).Should().Be(0x0A);
        target.Peek(0x0802).Should().Be(0x08, "the line is linked to the next, at $080A");
        (target.Peek(0x2D) | (target.Peek(0x2E) << 8)).Should().Be(0x080C, "VARTAB is past the program");

        target.LoadPrg([0x00, 0xC0, 0x60], run: false, entry: null);
        target.ProgramCounter.Should().Be(0xC000, "machine code starts at its first byte");
    }

    /// <summary>
    ///  The Machine view names the VIC-II, the processor, the ROMs, the SID, the CIAs and the joysticks.
    /// </summary>
    [TestMethod]
    public void MachineViewDescribesTheMachine()
    {
        C64DebugTarget pal = Launch(new() { ["video"] = "pal", ["sid"] = "8580", ["cia"] = "8521", ["kernal"] = 2 });
        Dictionary<string, string> rows = pal.Hardware().ToDictionary(row => row.Id, row => row.Value);
        string[] serial = ["ramExpansion", "printer", "serial8", "serial9", "serial10", "serial11"];
        string[] media = ["cassette", "cartridge"];
        rows.Keys.Should().Equal(["video", "cpu", "rom", "memory", "sound", "cia", "joysticks", .. media, .. serial]);
        rows["video"].Should().Be("PAL, the 6569");
        rows["cpu"].Should().Be("6510 at 0.99 MHz");
        rows["rom"].Should().StartWith("BASIC 2 901226-01 and kernal 901227-02", "from the dumps or the SDK's build");
        rows["sound"].Should().Be("SID 8580");
        rows["cia"].Should().Be("Two 8521s");
        rows["joysticks"].Should().Be("controllers off; port 1 centred, port 2 centred");
        pal.ThreadName.Should().Be("C64 (PAL) 6510");

        C64DebugTarget old = Launch(new() { ["vicModel"] = "6567r56a" });
        old.Hardware()[0].Value.Should().Be("NTSC, the 6567R56A");
        old.ThreadName.Should().Be("C64 6510");
    }

    /// <summary>
    ///  Off, the Machine view's joystick row says controllers are read once it runs, unless the launch turns them off.
    /// </summary>
    [TestMethod]
    public void OffMachineSaysControllersAreReadWhileItRuns()
    {
        string? on = Joysticks(new() { ["machine"] = "c64" });
        on.Should().Be("Controllers, read while it runs");
        string? off = Joysticks(new() { ["machine"] = "c64", ["controllers"] = false });
        off.Should().StartWith("controllers off");

        static string? Joysticks(JsonObject configuration) =>
            (OffMachine.Describe(new() { ["configuration"] = configuration })["hardware"] as JsonArray ?? [])
                .OfType<JsonObject>()
                .Single(row => row.String("id") == "joysticks")
                .String("value");
    }

    /// <summary>
    ///  The launch's <c>diskUnits</c> and <c>disks</c> put 1541s on the serial bus; the Machine view adds and removes
    ///  them, a saved machine's cards come back, and <c>retro/media</c> puts disks in them, protects them and takes
    ///  them out, and works the Datasette beside them.
    /// </summary>
    [TestMethod]
    public void DrivesJoinTheSerialBus()
    {
        string image = Path.Join(Path.GetTempPath(), $"retrocore-c64-{Guid.NewGuid():N}.d64");
        File.WriteAllBytes(image, new byte[174848]);
        try
        {
            JsonObject args = new() { ["diskUnits"] = new JsonArray(8, 10), ["disks"] = new JsonArray(image) };
            C64DebugTarget target = Launch(args);
            target.Machine.Disks.Select(unit => unit.Address).Should().Equal(8, 10);
            target.Machine.Disks.Select(unit => unit.Model).Should().Equal("1541", "1541");
            Rows(target).Should().Equal("1541 disk drive", "empty", "1541 disk drive", "empty");
            Disks(target).Single(disk => disk.String("device") == "disk8").Bool("mounted").Should().BeTrue();
            Disks(target).Single(disk => disk.String("device") == "disk10").Bool("mounted").Should().BeFalse();
            JsonArray? shown = target.DisplayState(running: false)["media"]?["disks"] as JsonArray;
            (shown?.Count ?? 0).Should().Be(2, "the panel's frame lists each drive");

            JsonObject media = target.Requests["retro/media"](new()
            {
                ["action"] = "writeProtect",
                ["device"] = "disk8",
                ["writeProtected"] = true
            });

            JsonObject? eight = (media["disks"] as JsonArray ?? []).OfType<JsonObject>().FirstOrDefault();
            eight?.String("device").Should().Be("disk8");
            (eight?.Bool("writeProtected") ?? false).Should().BeTrue("device 8's disk is protected");
            target.Requests["retro/media"](new() { ["action"] = "eject", ["device"] = "disk8" });
            Disks(target).Should().OnlyContain(disk => disk.Bool("mounted") == false);
            target.Requests["retro/media"](new() { ["action"] = "insert", ["device"] = "disk10", ["path"] = image });
            Disks(target).Single(disk => disk.String("device") == "disk10").Bool("mounted").Should().BeTrue();
            target.Requests["retro/media"](new() { ["action"] = "eject", ["device"] = "disk10" });
            target.StatusEvents().Single().Event.Should().Be("retro/media");

            // Without a device, retro/media works the Datasette, as on the VIC-20, and reports its tape.
            JsonObject recording = target.Requests["retro/media"](new() { ["action"] = "record" });
            (recording["cassette"] as JsonObject)?.Bool("recording").Should().BeTrue("RECORD over a blank tape");
            target.Requests["retro/media"](new() { ["action"] = "stop", ["device"] = "cassette" });
            target.Machine.Bus.Cassette.Mode.Should().Be(TapeMode.Stopped);
            target.Requests["retro/media"](new() { ["action"] = "eject", ["device"] = "cassette", ["discard"] = true });
            target.Machine.Bus.Cassette.Tape.Should().BeNull("the blank tape, discarded");

            target.HardwareAction("serial9", "add1541", []);
            target.HardwareAction("serial10", "removeCard", []);
            Rows(target).Should().Equal("1541 disk drive", "1541 disk drive", "empty", "empty");
            Action vic20 = () => target.HardwareAction("serial11", "add1540", []);
            vic20.Should().Throw<ArgumentException>().WithMessage("The serial11 hardware does not support add1540.");
            Action twice = () => target.HardwareAction("serial9", "add1541", []);
            twice.Should().Throw<ArgumentException>();

            target.Cards()?.ToJsonString().Should().Be("""{"8":"1541","9":"1541","10":"empty","11":"empty"}""");
            JsonObject saved = new() { ["8"] = "empty", ["11"] = "1541", ["12"] = "1541", ["10"] = "1540" };
            target.RestoreCards(saved).Should().Equal(
                "Device 12 cannot take the saved '1541'.",
                "Device 10 cannot take the saved '1540'.");

            target.Machine.Disks.Select(unit => unit.Address).Should().Equal(9, 11);
        }
        finally
        {
            File.Delete(image);
        }

        static IEnumerable<string> Rows(C64DebugTarget target) =>
            target.Hardware()
                .Where(row => row.Id.StartsWith("serial", StringComparison.Ordinal))
                .Select(row => row.Value);

        static IEnumerable<JsonObject> Disks(C64DebugTarget target) =>
            (target.StatusEvents().Single().Body["disks"] as JsonArray ?? []).OfType<JsonObject>();
    }

    /// <summary>
    ///  A <c>.d81</c> brings a 1581 beside a <c>.d64</c>'s 1541, which saves back and is kept among the cards; and
    ///  <c>diskModel</c> gives one without a disk.
    /// </summary>
    [TestMethod]
    public void ADiskOfA1581BringsTheDrive()
    {
        Cbm1581Tests.Roms();
        string root = Directory.CreateTempSubdirectory("retrocore-c64-1581-").FullName;
        try
        {
            string small = Path.Join(root, "small.d64");
            string large = Path.Join(root, "large.D81");
            File.WriteAllBytes(small, new byte[174848]);
            byte[] image = [.. Enumerable.Range(0, 819200).Select(index => (byte)(index >> 8))];
            File.WriteAllBytes(large, image);
            using C64DebugTarget target = Launch(new() { ["disks"] = new JsonArray(small, large) });
            target.Machine.Disks.Select(unit => unit.Model).Should().Equal("1541", "1581");
            HardwareRow row = target.Hardware().Single(row => row.Id == "serial9");
            row.Value.Should().Be("1581 disk drive");
            row.Devices.Should().Equal("disk9");

            Machines.Chips.FloppyDrive drive = ((Machines.Commodore.Serial.Cbm1581)target.Machine.Disks[1]).Drive;
            drive.Disk.Should().NotBeNull();
            string copy = Path.Join(root, "copy.d81");
            MediaActions.Device(drive, "save", new() { ["path"] = copy })?.String("outcome").Should().Be("saved");
            File.ReadAllBytes(copy).Should().Equal(image);

            target.HardwareAction("serial10", "add1581", []);
            target.Cards()?.ToJsonString().Should().Be("""{"8":"1541","9":"1581","10":"1581","11":"empty"}""");
            target.RestoreCards(new() { ["8"] = "1581", ["9"] = "1541" }).Should().BeEmpty();
            target.Machine.Disks.OrderBy(unit => unit.Address).Select(unit => unit.Model).Should().Equal("1581", "1541", "1581");

            using C64DebugTarget empty = Launch(new() { ["diskModel"] = "1581", ["diskUnits"] = new JsonArray(8) });
            empty.Machine.Disks.Should().ContainSingle().Which.Should().BeOfType<Machines.Commodore.Serial.Cbm1581>();
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  Without its ROM, which the SDK has no source of, a 1581 says which one it needs, and a saved one is left out.
    /// </summary>
    [TestMethod]
    public void A1581NeedsItsRom()
    {
        string root = Directory.CreateTempSubdirectory("retrocore-c64-no-1581-").FullName;
        try
        {
            const string Needs = "A 1581 needs its DOS, 318045-02.u2 of MAME's c1581 set*RETROCORE_C64_ROMS*";
            JsonObject args = new()
            {
                ["roms"] = "sdk", ["romDirectory"] = root
            };

            using C64DebugTarget target = Launch(args);
            args["diskModel"] = "1581";
            args["diskUnits"] = new JsonArray(8);
            FluentActions.Invoking(() => Launch(args)).Should().Throw<MissingRomsException>().WithMessage(Needs);

            target.Invoking(t => t.HardwareAction("serial8", "add1581", [])).Should().Throw<ArgumentException>().WithMessage(Needs);
            JsonObject saved = new() { ["8"] = "1581" };

            // A bad chip refuses a 1581, and no launch without one.
            File.WriteAllBytes(Path.Join(root, "318045-02.u2"), new byte[100]);
            Launch(new() { ["roms"] = "sdk", ["romDirectory"] = root }).Dispose();
            FluentActions.Invoking(() => Launch(args)).Should().Throw<ArgumentException>().WithMessage("*32*bytes*");
            target.RestoreCards(saved).Should().ContainSingle().Which.Should().Contain("bytes");
            File.Delete(Path.Join(root, "318045-02.u2"));
            target.RestoreCards(saved).Should().ContainSingle().Which.Should().StartWith("Device 8's 1581 has no ROMs:");
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  A launch refuses drives the 64 cannot have: a 1540, a device number outside 8-11 and more disks than drives.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesDrivesItCannotHave()
    {
        Refuses(new() { ["diskModel"] = "1540" }, "diskModel is 1541 or 1581 on the 64.");
        Refuses(new() { ["diskUnits"] = new JsonArray(7) }, "diskUnits holds different device numbers, 8 to 11.");
        Refuses(new() { ["diskUnits"] = 8 }, "diskUnits must be a list of device numbers, 8 to 11, such as [8].");
        Refuses(
            new() { ["diskUnits"] = new JsonArray(8), ["disks"] = new JsonArray("a.d64", "b.d64") },
            "disks names 2 images for 1 drives.");

        static void Refuses(JsonObject args, string message)
        {
            Action launch = () => Launch(args).Dispose();
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  The Datasette is the target's device, and its keys and tape work through the device actions: RECORD puts in a
    ///  blank tape, a TAP file goes in, PLAY moves it, rewind brings it back, STOP and eject reach the deck, and an
    ///  unknown action is refused.
    /// </summary>
    [TestMethod]
    public void DatasetteWorksThroughDeviceActions()
    {
        C64DebugTarget target = Launch(new() { ["machine"] = "c64" });
        CommodoreDatasette deck = target.Machine.Cassette;
        target.Devices.Installed.Should().Equal(deck);

        target.DeviceAction(deck, "record", []);
        deck.Tape.Should().NotBeNull();
        deck.Mode.Should().Be(TapeMode.Recording);
        target.DeviceAction(deck, "stop", []);
        deck.Mode.Should().Be(TapeMode.Stopped);
        string path = Path.Join(Path.GetTempPath(), $"c64-deck-{Guid.NewGuid():N}.tap");
        try
        {
            int[] pulses = [.. Enumerable.Repeat(400, 50_000)];
            File.WriteAllBytes(path, TapFormat.Write(pulses, TapFormat.C64Machine, TapFormat.Ntsc));
            target.DeviceAction(deck, "insert", new() { ["path"] = path });
        }
        finally
        {
            File.Delete(path);
        }

        (deck.Tape?.Pulses.Count ?? 0).Should().Be(50_000, "the TAP file went in");
        target.DeviceAction(deck, "play", []);
        deck.Mode.Should().Be(TapeMode.Playing);

        // Once the kernal is up, its interrupt runs the motor while PLAY is down, so the tape moves.
        target.Machine.RunFor(TimeSpan.FromSeconds(3));
        deck.Position.Should().BeGreaterThan(1000, "the kernal's interrupt ran the motor");
        target.DeviceAction(deck, "rewind", []);
        deck.Position.Should().Be(0);
        target.DeviceAction(deck, "eject", []);
        deck.Tape.Should().BeNull();
        FluentActions.Invoking(() => target.DeviceAction(deck, "fly", [])).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The launch's <c>cartridge</c> goes in the expansion port, and one that signs itself starts at power-on, which
    ///  the Machine view names; its <c>cassette</c> goes in the Datasette with PLAY down; Freeze presses only a
    ///  freezer's button; and a cartridge that cannot be read, or <c>cartridgeUltimax</c> without one, refuses.
    /// </summary>
    [TestMethod]
    public void CartridgeAndTapeComeFromTheLaunch()
    {
        // An 8K cartridge at $8000 that signs itself (CBM80 at $8004) and counts in a loop from its cold start, $8009.
        byte[] rom = new byte[0x2000];
        rom[0] = 0x09;
        rom[1] = 0x80;
        rom[2] = 0x09;
        rom[3] = 0x80;
        byte[] signature = [0xC3, 0xC2, 0xCD, 0x38, 0x30];
        signature.CopyTo(rom, 4);
        byte[] loop = [0xEE, 0x20, 0xD0, 0x4C, 0x09, 0x80];
        loop.CopyTo(rom, 9);
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-c64-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string cartridge = Path.Join(folder, "counter.bin");
        string tape = Path.Join(folder, "tape.tap");
        File.WriteAllBytes(cartridge, rom);
        int[] pulses = [.. Enumerable.Repeat(400, 1000)];
        File.WriteAllBytes(tape, TapFormat.Write(pulses, TapFormat.C64Machine, TapFormat.Ntsc));
        try
        {
            C64DebugTarget target = Launch(new() { ["cartridge"] = cartridge, ["cassette"] = tape });
            target.Boot(0.5);
            target.ProgramCounter.Should().BeInRange(0x8009, 0x800E, "the cartridge started at power-on");
            Dictionary<string, HardwareRow> rows = target.Hardware().ToDictionary(row => row.Id);
            rows["cartridge"].Value.Should().Be("counter.bin");
            rows["cassette"].Devices.Should().Equal(target.Machine.Cassette.Id);
            target.Machine.Cassette.Mode.Should().Be(TapeMode.Playing, "the launch's tape goes in with PLAY down");
            target.Key(C64DebugTarget.FreezeKey).Should().BeFalse("a plain cartridge has no freeze button");
            Launch([]).Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("empty");

            // A freezer's button: an Action Replay, as a .crt, which Freeze presses.
            string freezer = Path.Join(folder, "replay.crt");
            byte[] replay = C64Cartridge.FromImages(
                C64CartridgeType.ActionReplay,
                exrom: false,
                game: false,
                new byte[0x8000],
                romH: null,
                "ACTION REPLAY").ToCrt();

            File.WriteAllBytes(freezer, replay);
            using C64DebugTarget frozen = Launch(new() { ["cartridge"] = freezer });
            string replayRow = frozen.Hardware().Single(row => row.Id == "cartridge").Value;
            replayRow.Should().Be("ACTION REPLAY, Action Replay, which Freeze stops");
            frozen.Key(C64DebugTarget.FreezeKey).Should().BeTrue("an Action Replay has the button");

            Launch(new() { ["cartridgeUltimax"] = false }).Dispose();
            Action ultimax = () => Launch(new() { ["cartridgeUltimax"] = true }).Dispose();
            ultimax.Should().Throw<ArgumentException>().WithMessage("cartridgeUltimax needs a cartridge.");
            File.WriteAllBytes(cartridge, new byte[100]);
            Action unread = () => Launch(new() { ["cartridge"] = cartridge }).Dispose();
            unread.Should().Throw<ArgumentException>().WithMessage("The cartridge cannot be loaded: *");
            Action list = () => Launch(new() { ["cartridge"] = new JsonArray(cartridge) }).Dispose();
            list.Should().Throw<ArgumentException>().WithMessage("cartridge is one file's path on the 64.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static C64DebugTarget Launch(JsonObject args)
    {
        // The ROMs the host chooses, MAME's dumps or the SDK's build, and no controller thread.
        args["controllers"] = false;
        return C64DebugTarget.Launch(args);
    }

    // A launch on MAME's dumps, or the test inconclusive without a whole set where the host looks for them.
    private static C64DebugTarget DumpsLaunch(JsonObject args)
    {
        args["roms"] = "dumps";
        try
        {
            return Launch(args);
        }
        catch (ArgumentException exception)
            when (exception.Message.StartsWith("roms is dumps, but there are none")
                || exception.Message.Contains("is missing; romDirectory needs"))
        {
            Assert.Inconclusive($"MAME's c64 set, where the debug host looks for it: {exception.Message}");
            throw;
        }
    }
}
