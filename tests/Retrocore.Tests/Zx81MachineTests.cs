// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The ZX80's and ZX81's board without their ROMs: memory, the keyboard, the characters that the board takes from the
///  Z80, its pulses and NMIs; and, with their ROMs, typing and BASIC.
/// </summary>
[TestClass]
public class Zx81MachineTests
{
    // Where test programs run, in the copy of the RAM where the board leaves instructions alone.
    private const ushort Program = 0x4000;

    // The same RAM where it takes characters.
    private const ushort Text = 0xC000;

    /// <summary>
    ///  A14 alone chooses between ROM and RAM, so both come again; a ZX80's ROM needs A12 clear besides.
    /// </summary>
    [TestMethod]
    public void Memory()
    {
        byte[] rom = new byte[Zx81Roms.Zx81Size];
        rom[0x1234] = 0x5A;
        Zx81Bus bus = new Zx81Machine(Zx81Model.Zx81, new(rom)).Bus;
        foreach (ushort address in (ReadOnlySpan<ushort>)[0x1234, 0x3234, 0x9234, 0xB234])
        {
            bus.Write(address, 0);
            bus.Read(address).Should().Be(0x5A);
            bus.AreaAt(address).Should().Be(Zx81MemoryArea.Rom);
        }

        bus.Write(0x4001, 0xA5);
        foreach (ushort address in (ReadOnlySpan<ushort>)[0x4001, 0x4401, 0x7C01, 0xC001, 0xFC01])
        {
            bus.Read(address).Should().Be(0xA5);
            bus.AreaAt(address).Should().Be(Zx81MemoryArea.Ram);
        }

        Zx81Bus zx80 = Machine(Zx81Model.Zx80).Bus;
        zx80.Read(0x0FFF).Should().Be(0);
        zx80.Read(0x1000).Should().Be(0xFF);
        zx80.AreaAt(0x3000).Should().Be(Zx81MemoryArea.Empty);
        zx80.AreaAt(0x2000).Should().Be(Zx81MemoryArea.Rom);
    }

    /// <summary>
    ///  Each model has its RAM, or 16 KB with a pack, and takes no other, nor another's ROM.
    /// </summary>
    [TestMethod]
    public void Models()
    {
        Machine(Zx81Model.Zx81).Bus.Ram.Length.Should().Be(0x400);
        Machine(Zx81Model.Zx80).Bus.Ram.Length.Should().Be(0x400);
        Machine(Zx81Model.Ts1000).Bus.Ram.Length.Should().Be(0x800);
        Machine(Zx81Model.Ts1500).Bus.Ram.Length.Should().Be(0x4000);
        new Zx81Machine(Zx81Model.Zx80, new(new byte[Zx81Roms.Zx80Size]), 16).Bus.Ram.Length.Should().Be(0x4000);
        ((Action)(() => _ = new Zx81Machine(Zx81Model.Zx81, new(new byte[Zx81Roms.Zx81Size]), 2)))
            .Should().Throw<ArgumentOutOfRangeException>();

        ((Action)(() => _ = new Zx81Machine(Zx81Model.Zx81, new(new byte[Zx81Roms.Zx80Size]))))
            .Should().Throw<ArgumentException>();

        ((Action)(() => _ = new Zx81Roms(new byte[0x4000]))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A port with A0 clear reads the keys of the half-rows its high byte selects, and whether the television is a 60
    ///  Hz one; others read nothing.
    /// </summary>
    [TestMethod]
    public void KeyboardPort()
    {
        Zx81Machine machine = Machine(Zx81Model.Zx81);
        machine.Bus.In(0x00FE).Should().Be(0x7F);
        machine.Bus.In(0x00FF).Should().Be(0xFF);
        machine.Bus.Keyboard.SetKey(Zx81Key.Shift, down: true);
        machine.Bus.Keyboard.SetKey(Zx81Key.H, down: true);
        machine.Bus.In(0xFEFE).Should().Be(0x7E);
        machine.Bus.In(0xBFFE).Should().Be(0x6F);
        machine.Bus.In(0xFDFE).Should().Be(0x7F);
        machine.Bus.In(0x00FE).Should().Be(0x6E);
        machine.Bus.Keyboard.ReleaseAll();
        machine.Bus.In(0x00FE).Should().Be(0x7F);
        Machine(Zx81Model.Ts1000).Bus.In(0x00FE).Should().Be(0x3F);
    }

    /// <summary>
    ///  Above $8000 the Z80 gets a NOP for a character, and the instruction where bit 6 is set; below, and for bytes
    ///  that it doesn't fetch as an opcode, what is there.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Zx81Model.Zx81)]
    [DataRow(Zx81Model.Zx80)]
    public void CharactersRunAsNops(Zx81Model model)
    {
        // INC A is $3C, a character, and LD A,H is $7C, an instruction.
        Zx81Machine machine = Machine(model, Text, "3C 7C 3C 3E 3C");
        machine.Processor.Registers = machine.Processor.Registers with { A = 1, HL = 0x5000 };
        machine.StepInstruction().Cycles.Should().Be(4);
        machine.Processor.Registers.A.Should().Be(1);
        machine.StepInstruction();
        machine.Processor.Registers.A.Should().Be(0x50);
        machine.Bus.Read(Text).Should().Be(0x3C, "the debugger sees the character");

        machine.Processor.Registers = machine.Processor.Registers with { PC = Program };
        machine.StepInstruction();
        machine.Processor.Registers.A.Should().Be(0x51);

        machine = Machine(model, Program, "3A 00 C0");
        machine.StepInstruction();
        machine.Processor.Registers.A.Should().Be(0x3A);
    }

    /// <summary>
    ///  INT is A6, as it is in the last T-state of an instruction: a refresh address with bit 6 clear interrupts.
    /// </summary>
    [TestMethod]
    public void RefreshInterrupts()
    {
        // An EI, then characters.
        Zx81Machine machine = Machine(Zx81Model.Zx81, Text, "FB 00 00 00 00 00");
        machine.Processor.Registers = machine.Processor.Registers with
        {
            InterruptMode = 1,
            R = 0x7C,
            SP = 0x4100
        };

        // R is $7C, $7D, $7E, $7F and then $00 in the refresh of the fifth.
        for (int i = 0; i < 5; i++) { machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        ProcessorExecutionResult result = machine.StepInstruction();
        result.Stop.Should().Be(StepStop.InterruptEntered);
        result.Cycles.Should().Be(13);
        machine.Processor.Registers.PC.Should().Be(0x0038);
    }

    /// <summary>
    ///  The ZX81's ULA makes an NMI every 207 T-states, once a port with A0 clear is written and until one with A1
    ///  clear is. The Z80 waits while it lasts.
    /// </summary>
    [TestMethod]
    public void NonMaskableInterrupts()
    {
        // OUT ($FE),A, then a loop of NOPs, and at $0066 a RETN.
        byte[] rom = new byte[Zx81Roms.Zx81Size];
        (rom[0x66], rom[0x67]) = (0xED, 0x45);
        Zx81Machine machine = Machine(Zx81Model.Zx81, Program, "D3 FE 00 18 FD", rom);
        List<ulong> starts = [];
        int held = 0;
        bool wasLow = false;
        while (starts.Count < 5)
        {
            machine.StepCycle();
            bool isLow = machine.Bus.Display.InterruptRequest;
            if (isLow && !wasLow) { starts.Add(machine.Clock); }
            if (machine.Processor.IsHeld && starts.Count == 1) { held++; }
            wasLow = isLow;
        }

        starts.Zip(starts.Skip(1), (first, second) => second - first).Should().AllBeEquivalentTo(207ul);

        // The Z80 looks at WAIT only in the second T-state of an access, so the first few of the 16 can pass.
        held.Should().BeInRange(12, 16);

        machine.Bus.Out(0xFD, 0);
        for (int i = 0; i < 500; i++)
        {
            machine.StepCycle();
            machine.Bus.Display.InterruptRequest.Should().BeFalse();
        }
    }

    /// <summary>
    ///  A Z80 that waits in HALT for an NMI goes on at the same T-state of the line, whenever it halted.
    /// </summary>
    [TestMethod]
    public void HaltedProcessorSynchronizes()
    {
        List<ulong> latencies = [];
        for (int delay = 0; delay < 8; delay++)
        {
            Zx81Machine machine = Machine(Zx81Model.Zx81, Program, "D3 FE 76");
            machine.Run((ulong)(64 + delay));
            machine.Processor.Reset();
            machine.Processor.Registers = machine.Processor.Registers with { PC = Program, SP = 0x4100 };
            while (!machine.Bus.Display.InterruptRequest) { machine.StepCycle(); }
            while (machine.Bus.Display.InterruptRequest) { machine.StepCycle(); }
            ulong end = machine.Clock;
            while (machine.Processor.Registers.PC != 0x0066 || !machine.Processor.IsInstructionBoundary)
            {
                machine.StepCycle();
            }

            latencies.Add(machine.Clock - end);
        }

        latencies.Distinct().Should().HaveCount(1);
    }

    /// <summary>
    ///  Reading the keyboard holds the count of a character's lines at 0 until a port is written; then every line's
    ///  pulse counts it. The ZX80 has a pulse only after it uses a port or takes an interrupt.
    /// </summary>
    [TestMethod]
    public void CharacterLines()
    {
        Zx81Machine machine = Machine(Zx81Model.Zx81, Program, "18 FE");
        machine.Bus.In(0x00FE);
        machine.Run(5 * 207);
        machine.Bus.Display.CharacterLine.Should().Be(0);
        machine.Bus.Out(0x00FF, 0);
        machine.Run(3 * 207);
        machine.Bus.Display.CharacterLine.Should().Be(3);

        machine = Machine(Zx81Model.Zx80, Program, "18 FE");
        machine.Run(1000);
        machine.Bus.Display.CharacterLine.Should().Be(0, "nothing has asked for a pulse");
        machine.Bus.In(0x00FE);
        machine.Run(1000);
        machine.Bus.Out(0x00FF, 0);
        machine.Run(1000);
        machine.Bus.Display.CharacterLine.Should().Be(0);
        for (int line = 1; line < 10; line++)
        {
            machine.Bus.Out(0x00FF, 0);
            machine.Run(207);
            machine.Bus.Display.CharacterLine.Should().Be(line & 7);
        }

        // A write straight after the read ends that pulse, and asks for no other.
        machine.Bus.In(0x00FE);
        machine.Run(12);
        machine.Bus.Out(0x00FF, 0);
        machine.Run(1000);
        machine.Bus.Display.CharacterLine.Should().Be(0);
    }

    /// <summary>
    ///  A program's own picture may have more lines than a television's, as high resolution ones do: it is one picture.
    /// </summary>
    [TestMethod]
    public void TallPicturesAreWhole()
    {
        Zx81Machine machine = Machine(Zx81Model.Zx81, Program, "18 FE");
        Sync();
        ulong frames = machine.Bus.Display.Frames;
        machine.Run(375 * Zx81Display.CyclesPerLine);
        machine.Bus.Display.Frames.Should().Be(frames);
        Sync();
        machine.Bus.Display.Frames.Should().Be(frames + 1);

        void Sync()
        {
            machine.Bus.In(0x00FE);
            machine.Run(1000);
            machine.Bus.Out(0x00FF, 0);
            machine.Run(10);
        }
    }

    /// <summary>
    ///  A debugger sees the character, not the NOP, while WAIT holds the Z80's fetch of it.
    /// </summary>
    [TestMethod]
    public void PeekSeesHeldCharacter()
    {
        const byte Character = 0x3C;
        Zx81Machine machine = Machine(Zx81Model.Zx81, Text, string.Concat(Enumerable.Repeat("3C", 0x100)));
        machine.Bus.Out(0xFE, 0);
        int held = 0;
        for (int i = 0; i < 40; i++)
        {
            machine.StepCycle();
            ((IMachine)machine).Peek(Text).Should().Be(Character);
            if (machine.Processor.IsHeld) { held++; }
        }

        held.Should().BePositive();
    }

    /// <summary>
    ///  A reset lets go of the key being typed, and the keys after it wait for the ROM.
    /// </summary>
    [TestMethod]
    public void ResetReleasesTypedKey()
    {
        Zx81Machine machine = Machine(Zx81Model.Zx81, Program, "18 FE");
        machine.Bus.Typing.Type('A').Should().BeTrue();
        machine.Bus.Typing.Type('B').Should().BeTrue();
        while (!machine.Bus.Keyboard.IsDown(Zx81Key.A)) { machine.StepCycle(); }
        machine.Reset();
        machine.Bus.Keyboard.IsDown(Zx81Key.A).Should().BeFalse();
        machine.Bus.Typing.Pending.Should().Be(1);
    }

    /// <summary>
    ///  The ROM, not the board, has the characters' keys: a ZX80 with the ZX81's types as a ZX81.
    /// </summary>
    [TestMethod]
    public void TypingFollowsTheRom()
    {
        Machine(Zx81Model.Zx80).Bus.Typing.Key('"').Should().Be((Zx81Key.Y, true));
        Zx81Machine upgraded = Machine(Zx81Model.Zx80, rom: new byte[Zx81Roms.Zx81Size]);
        upgraded.Bus.Typing.Key('"').Should().Be((Zx81Key.P, true));
        upgraded.Bus.Typing.LastKey.Should().Be(Zx81Typing.Function);
    }

    /// <summary>
    ///  The ROM starts, and takes a program typed to it, whose every kind of character comes out on the screen.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">Its ROM's file, or null for the usual one.</param>
    /// <param name="ram">Its RAM in KB, or null for what it has inside.</param>
    [TestMethod]
    [DataRow(Zx81Model.Zx81, null, null)]
    [DataRow(Zx81Model.Zx81, "zx81.rom", 16)]
    [DataRow(Zx81Model.Zx81, "zx81a.rom", null)]
    [DataRow(Zx81Model.Zx80, null, null)]
    [DataRow(Zx81Model.Zx80, "../zx81/zx81.rom", null)]
    [DataRow(Zx81Model.Ts1000, null, null)]
    [DataRow(Zx81Model.Ts1500, null, null)]
    public void BasicRunsWhatIsTyped(Zx81Model model, string? rom, int? ram)
    {
        const string Line = "HI:;?/()$=+-,><* ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.";
        Zx81Machine machine = new(model, Zx81MameTraces.LoadRomsOrBuild(model, rom), ram);
        char print = IsZx80Rom(machine) ? 'O' : 'P';
        foreach (char character in $"10 {print}\"{Line}\"\n20 {print}\"END\"\nR\n")
        {
            ((IKeyboard)machine).Type(character).Should().BeTrue();
        }

        while (machine.Bus.Typing.Pending > 0)
        {
            machine.Clock.Should().BeLessThan(200ul * Zx81Machine.ClockHertz, "the keys are typed");
            machine.StepCycle();
        }

        machine.Run(3 * Zx81Machine.ClockHertz);
        string[] screen = Screen(machine);
        string.Concat(screen[0].PadRight(32), screen[1]).Should().Be(Line);
        screen[2].Should().Be("END");
    }

    /// <summary>
    ///  Gets the text of the screen's rows from the display file.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The rows, with no spaces at their ends.</returns>
    internal static string[] Screen(Zx81Machine machine)
    {
        const string Rest = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
        bool isZx80 = IsZx80Rom(machine);
        string characters = (isZx80 ? " \"##########`$:?()-+*/=><;,." : " ##########\"`$:?()><=+-*/;,.") + Rest;
        int address = (machine.Bus.Read(0x400C) | (machine.Bus.Read(0x400D) << 8)) + 1;
        List<char> text = [];
        for (int rows = 0; rows < 24; address++)
        {
            byte code = machine.Bus.Read((ushort)address);
            if ((code & 0x40) != 0)
            {
                text.Add('\n');
                rows++;
            }
            else
            {
                text.Add(characters[code & 0x3F]);
            }
        }

        return [.. string.Concat(text).Split('\n').Select(row => row.TrimEnd())];
    }

    // The ZX80's ROM isn't there twice in 8K: nothing answers its second half.
    private static bool IsZx80Rom(Zx81Machine machine) => machine.Bus.AreaAt(0x1000) == Zx81MemoryArea.Empty;

    // Makes a machine about to run a program in its RAM.
    private static Zx81Machine Machine(Zx81Model model, ushort start = 0, string? program = null, byte[]? rom = null)
    {
        rom ??= new byte[model == Zx81Model.Zx80 ? Zx81Roms.Zx80Size : Zx81Roms.Zx81Size];
        Zx81Machine machine = new(model, new(rom));
        if (program is null) { return machine; }
        byte[] bytes = Convert.FromHexString(program.Replace(" ", ""));
        for (int i = 0; i < bytes.Length; i++) { machine.Bus.Write((ushort)(start + i), bytes[i]); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = start, SP = 0x4100 };
        return machine;
    }
}
