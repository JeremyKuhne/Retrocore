// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines;
using Retrocore.Machines.Spectrum;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Spectrum's board, most of it without its ROM: memory, the ULA's port, its interrupt and the clock it stops,
///  what it leaves on the data bus, the keyboard and the picture.
/// </summary>
[TestClass]
public class SpectrumMachineTests
{
    // The T-state of the first picture line, from the interrupt, in which the ULA first keeps the Z80 from its RAM.
    private const int FirstHold = 14335;

    /// <summary>
    ///  The ROM isn't written, the 48K machine has RAM above it, and the 16K one nothing in the upper half.
    /// </summary>
    [TestMethod]
    public void Memory()
    {
        SpectrumBus bus = Machine().Bus;
        bus.Write(0x0000, 0x55);
        bus.Read(0x0000).Should().Be(0);
        foreach (ushort address in (ReadOnlySpan<ushort>)[0x4000, 0x7FFF, 0x8000, 0xC000, 0xFFFF])
        {
            bus.Write(address, (byte)(address >> 8));
            bus.Read(address).Should().Be((byte)(address >> 8));
            bus.AreaAt(address).Should().Be(SpectrumMemoryArea.Ram);
            bus.IsShared(address).Should().Be(address < 0x8000);
        }

        SpectrumBus small = Machine(SpectrumModel.Spectrum16K).Bus;
        small.Write(0x8000, 0x55);
        small.Read(0x8000).Should().Be(0xFF);
        small.AreaAt(0x8000).Should().Be(SpectrumMemoryArea.Empty);
        small.Write(0x7FFF, 0x55);
        small.Read(0x7FFF).Should().Be(0x55);

        ((Action)(() => _ = new SpectrumRoms(new byte[0x2000]))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  An opcode's fetch from the shared RAM waits for the ULA's reads: six T-states at the most, none in two of
    ///  eight, for the 128 T-states of each of the picture's 192 lines, and never above that RAM.
    /// </summary>
    /// <param name="start">The T-state, from the first in which it can wait.</param>
    /// <param name="wait">The T-states it waits.</param>
    [TestMethod]
    [DataRow(-1, 0)]
    [DataRow(0, 6)]
    [DataRow(1, 5)]
    [DataRow(2, 4)]
    [DataRow(3, 3)]
    [DataRow(4, 2)]
    [DataRow(5, 1)]
    [DataRow(6, 0)]
    [DataRow(7, 0)]
    [DataRow(8, 6)]
    [DataRow(120, 6)]
    [DataRow(128, 0)]
    [DataRow(223, 0)]
    [DataRow(224, 6)]
    [DataRow(191 * 224, 6)]
    [DataRow(192 * 224, 0)]
    public void FetchesWaitForThePicture(int start, int wait)
    {
        MachineAt(FirstHold + start, 0x6000).StepInstruction().Cycles.Should().Be((ulong)(4 + wait));
        MachineAt(FirstHold + start, 0x8000).StepInstruction().Cycles.Should().Be(4);
    }

    /// <summary>
    ///  Every kind of access waits: data read and written, T-states with an address of the shared RAM left on the
    ///  bus, the ULA's port once, and other ports at such an address in each T-state.
    /// </summary>
    /// <param name="code">The instruction in hexadecimal, run above the shared RAM with $4000 in HL.</param>
    /// <param name="bc">BC.</param>
    /// <param name="cycles">The T-states it takes from the first in which it can wait.</param>
    [TestMethod]
    [DataRow("7E", 0x0000, 4 + 2 + 3)]                          // LD A,(HL)
    [DataRow("77", 0x0000, 4 + 2 + 3)]                          // LD (HL),A
    [DataRow("34", 0x0000, 4 + 2 + 3 + 5 + 1 + 3)]              // INC (HL)
    [DataRow("00", 0x0000, 4)]
    [DataRow("ED78", 0x00FE, 8 + 1 + 5 + 3)]                    // IN A,(C)
    [DataRow("ED78", 0x40FE, 8 + 6 + 1 + 3)]
    [DataRow("ED78", 0x00FF, 8 + 4)]
    [DataRow("ED78", 0x40FF, 8 + 6 + 1 + 1 + 6 + 1 + 1)]
    [DataRow("ED79", 0x00FE, 8 + 1 + 5 + 3)]                    // OUT (C),A
    public void EveryAccessWaits(string code, int bc, int cycles)
    {
        SpectrumMachine machine = MachineAt(FirstHold, 0x8000, Convert.FromHexString(code));
        machine.Processor.Registers = machine.Processor.Registers with { HL = 0x4000, BC = (ushort)bc };
        machine.StepInstruction().Cycles.Should().Be((ulong)cycles);
        machine.Processor.CycleCount.Should().BeLessThanOrEqualTo(machine.Clock);
    }

    /// <summary>
    ///  A reset in the middle of an instruction starts a fetch next, which waits like any other.
    /// </summary>
    [TestMethod]
    public void ResetStartsAFetch()
    {
        SpectrumMachine machine = MachineAt(FirstHold - 1, 0x8000);
        machine.StepCycle();
        machine.Reset();
        machine.Processor.NextPhase.Should().Be(Z80BusPhase.Idle);
        machine.Processor.NextAddress.Should().Be(0);
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x6000 };
        machine.StepInstruction().Cycles.Should().Be(10);
    }

    /// <summary>
    ///  The interrupt comes once a frame and is held for 32 T-states, so that a Z80 that lets interrupts in later has
    ///  missed it.
    /// </summary>
    [TestMethod]
    public void FrameInterrupts()
    {
        // IM 1; EI; JR $.
        SpectrumMachine machine = MachineAt(0, 0x8000, 0xED, 0x56, 0xFB, 0x18, 0xFE);
        ulong entered = 0;
        for (int interrupts = 0; interrupts < 3; interrupts++)
        {
            while (machine.StepInstruction().Stop != StepStop.InterruptEntered) { machine.IsHeld.Should().BeFalse(); }
            machine.Bus.Ula.Cycle.Should().BeLessThan(32 + 13);
            if (entered != 0) { (machine.Clock - entered).Should().BeInRange(69888 - 32, 69888 + 32); }
            entered = machine.Clock;
            machine.Processor.Registers = machine.Processor.Registers with { PC = 0x8002 };
            while (machine.Bus.Ula.InterruptRequest) { machine.StepCycle(); }
        }

        SpectrumMachine late = MachineAt(31, 0x8000, 0xFB, 0x18, 0xFE);
        for (int i = 0; i < 1000; i++) { late.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
    }

    /// <summary>
    ///  A port that nothing answers reads what the ULA reads: two bytes of picture, each with its attribute after it,
    ///  in every eight T-states of a line.
    /// </summary>
    [TestMethod]
    public void EmptyPortsReadThePicture()
    {
        // IN A,($FF) with the port's cycle's last T-state the eleventh.
        const int FirstRead = 14338;
        for (int start = -2; start < 12; start++)
        {
            SpectrumMachine machine = MachineAt(FirstRead + 224 + start - 10, 0x8000, 0xDB, 0xFF);
            machine.Bus.Write(0x4100, 0x11);
            machine.Bus.Write(0x5800, 0x12);
            machine.Bus.Write(0x4101, 0x13);
            machine.Bus.Write(0x5801, 0x14);
            machine.Bus.Write(0x4102, 0x15);
            machine.Bus.Write(0x5802, 0x16);
            machine.StepInstruction();
            machine.Processor.Registers.A.Should().Be(
                start switch
                {
                    0 => 0x11,
                    1 => 0x12,
                    2 => 0x13,
                    3 => 0x14,
                    8 => 0x15,
                    9 => 0x16,
                    10 or 11 => 0,
                    _ => 0xFF
                },
                $"at {start}");
        }
    }

    /// <summary>
    ///  Any even port reads the keys of the half-rows its upper address lines select, and keys held and typed don't let
    ///  go of each other.
    /// </summary>
    [TestMethod]
    public void KeyboardMatrix()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        (bus.In(0x00FE) & 0x1F).Should().Be(0x1F);
        bus.Keyboard.SetKey(SpectrumKey.CapsShift, down: true);
        bus.Keyboard.SetKey(SpectrumKey.P, down: true);
        (bus.In(0xFEFE) & 0x1F).Should().Be(0x1E);
        (bus.In(0xDF00) & 0x1F).Should().Be(0x1E, "any even port is the ULA's");
        (bus.In(0xFDFE) & 0x1F).Should().Be(0x1F);
        (bus.In(0xFDFE) & 0xA0).Should().Be(0xA0);

        bus.Typing.Type('p').Should().BeTrue();
        machine.Run((ulong)(bus.Ula.CyclesPerFrame * (SpectrumTyping.DownFrames + SpectrumTyping.UpFrames + 1)));
        bus.Typing.IsActive.Should().BeFalse();
        bus.Keyboard.IsDown(SpectrumKey.P).Should().BeTrue("the user still holds it");
        bus.Keyboard.ReleaseAll();
        (bus.In(0x00FE) & 0x1F).Should().Be(0x1F);

        // A key that isn't one is refused and leaves nothing held.
        foreach (int unknown in (ReadOnlySpan<int>)[-1, 5, 0x3D, 0x7F])
        {
            Action hold = () => bus.Keyboard.SetKey((SpectrumKey)unknown, down: true);
            hold.Should().Throw<ArgumentOutOfRangeException>();
            Action type = () => bus.Typing.Type((SpectrumKey)unknown);
            type.Should().Throw<ArgumentOutOfRangeException>();
        }

        (bus.In(0x00FE) & 0x1F).Should().Be(0x1F);
        bus.Keyboard.ReleaseAll();
        bus.Typing.IsActive.Should().BeFalse();

        // A key of the Spectrum+ that closes two contacts.
        IKeyMatrix matrix = machine;
        matrix.Press(SpectrumMachine.FirstMatrixKey + (int)SpectrumKey.Delete).Should().BeTrue();
        (bus.In(0xFEFE) & 0x1F).Should().Be(0x1E);
        (bus.In(0xEFFE) & 0x1F).Should().Be(0x1E, "CAPS SHIFT and 0");
        matrix.Release(SpectrumMachine.FirstMatrixKey + (int)SpectrumKey.Delete);
        (bus.In(0x00FE) & 0x1F).Should().Be(0x1F);
        matrix.Press('a').Should().BeFalse();
        matrix.Press(SpectrumMachine.FirstMatrixKey + 0xFF).Should().BeFalse();
    }

    /// <summary>
    ///  Characters have the keys they are printed on, with the shift that gives them.
    /// </summary>
    [TestMethod]
    public void TypingCharacters()
    {
        for (int code = ' '; code < 0x7F; code++)
        {
            (SpectrumTyping.Key(code) is null).Should().Be("[]{}|\\~".Contains((char)code), $"'{(char)code}'");
        }

        SpectrumTyping.Key('p').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.P, null));
        SpectrumTyping.Key('P').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.P, SpectrumKey.CapsShift));
        SpectrumTyping.Key('"').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.P, SpectrumKey.SymbolShift));
        SpectrumTyping.Key('0').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.D0, null));
        SpectrumTyping.Key('5').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.D5, null));
        SpectrumTyping.Key('6').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.D6, null));
        SpectrumTyping.Key('9').Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.D9, null));
        SpectrumTyping.Key(3).Should().Be(((SpectrumKey, SpectrumKey?))(SpectrumKey.Break, null));
        SpectrumTyping.Key(SpectrumTyping.LastSpecialKey)?.Key.Should().Be(SpectrumKey.ExtendMode);
        SpectrumTyping.Key(SpectrumTyping.LastSpecialKey + 1).Should().BeNull();
    }

    /// <summary>
    ///  A shift is down for a frame before its key and until it is let go, so the scan that first finds the key finds its
    ///  shift.
    /// </summary>
    /// <param name="code">The character typed.</param>
    /// <param name="shift">Its shift.</param>
    /// <param name="key">Its key.</param>
    [TestMethod]
    [DataRow('\b', SpectrumKey.CapsShift, SpectrumKey.D0)]
    [DataRow('A', SpectrumKey.CapsShift, SpectrumKey.A)]
    [DataRow('"', SpectrumKey.SymbolShift, SpectrumKey.P)]
    public void AShiftIsTypedBeforeItsKey(int code, SpectrumKey shift, SpectrumKey key)
    {
        const int Frame = 10;
        SpectrumKeyboard keyboard = new();
        SpectrumTyping typing = new(keyboard, Frame);
        typing.Type(code).Should().BeTrue();
        typing.Type(code).Should().BeTrue();
        int[] shifted = new int[2];
        int[] pressed = new int[2];
        for (int i = 0; i < 2; i++)
        {
            for (; !keyboard.IsDown(shift); typing.Tick()) { keyboard.IsDown(key).Should().BeFalse(); }
            for (; !keyboard.IsDown(key); typing.Tick()) { shifted[i]++; }
            for (; keyboard.IsDown(key); typing.Tick())
            {
                keyboard.IsDown(shift).Should().BeTrue();
                pressed[i]++;
            }
        }

        shifted.Should().AllBeEquivalentTo(SpectrumTyping.ShiftFrames * Frame);
        pressed.Should().AllBeEquivalentTo(SpectrumTyping.DownFrames * Frame);
        while (typing.IsActive) { typing.Tick(); }
        keyboard.Read(0).Should().Be(0x1F);
    }

    /// <summary>
    ///  The picture has its bitmap's dots in their squares' colours, and squares that flash change places with their
    ///  paper every 16 frames.
    /// </summary>
    [TestMethod]
    public void Picture()
    {
        SpectrumMachine machine = MachineAt(0, 0x8000, 0x18, 0xFE);
        SpectrumBus bus = machine.Bus;
        bus.Out(0xFE, 1);

        // The third line of the second row of the middle third, in its fourth square: bright yellow on blue, flashing.
        int line = 64 + 8 + 2;
        bus.Write((ushort)(0x4000 + SpectrumUla.BitmapAddress(line, 3)), 0x80);
        SpectrumUla.BitmapAddress(line, 3).Should().Be(0x0A23);
        SpectrumUla.AttributeAddress(line, 3).Should().Be(0x1923);
        bus.Write(0x5923, 0b1100_1010 + 4);
        machine.Run((ulong)bus.Ula.CyclesPerFrame);
        Dot(bus.Ula, 0, 0).Should().Be(0x0000BF, "the border is blue");
        Dot(bus.Ula, 48 + 24, 48 + line).Should().Be(0xFFFF00);
        Dot(bus.Ula, 48 + 25, 48 + line).Should().Be(0x0000FF);
        Dot(bus.Ula, 48 + 23, 48 + line).Should().Be(0x000000);
        machine.Run((ulong)bus.Ula.CyclesPerFrame * 16);
        Dot(bus.Ula, 48 + 24, 48 + line).Should().Be(0x0000FF);
        Dot(bus.Ula, 48 + 25, 48 + line).Should().Be(0xFFFF00);
    }

    /// <summary>
    ///  A Kempston interface answers its port with the switches; the others press number keys, which the keyboard's
    ///  own holds outlast.
    /// </summary>
    [TestMethod]
    public void Joysticks()
    {
        SpectrumBus bus = Machine().Bus;
        SpectrumJoystick all = SpectrumJoystick.Left | SpectrumJoystick.Up;
        bus.SetJoystick(0, all);
        bus.In(0x001F).Should().Be(0xFF, "there is no interface");
        bus.JoystickInterface = SpectrumJoystickInterface.Kempston;
        bus.In(0x001F).Should().Be(0x0A);
        bus.In(0x001E).Should().Be(0x0A, "it wins over the ULA");
        (bus.In(0xEFFE) & 0x1F).Should().Be(0x1F);

        // Bits of a half-row: 0 to 6 from A12, and 1 to 5 from A11.
        bus.JoystickInterface = SpectrumJoystickInterface.Sinclair;
        (bus.In(0xEFFE) & 0x1F).Should().Be(0x1F & ~0b1_0010);
        bus.SetJoystick(1, SpectrumJoystick.Left | SpectrumJoystick.Fire);
        (bus.In(0xF7FE) & 0x1F).Should().Be(0x1F & ~0b1_0001);
        bus.JoystickInterface = SpectrumJoystickInterface.Cursor;
        (bus.In(0xEFFE) & 0x1F).Should().Be(0x1F & ~0b0_1000, "up is 7");
        (bus.In(0xF7FE) & 0x1F).Should().Be(0x1F & ~0b1_0000, "left is 5");

        bus.Keyboard.SetKey(SpectrumKey.D7, down: true);
        bus.SetJoystick(0, SpectrumJoystick.None);
        (bus.In(0xEFFE) & 0x1F).Should().Be(0x1F & ~0b0_1000);
        (bus.In(0xF7FE) & 0x1F).Should().Be(0x1F);
    }

    /// <summary>
    ///  A cartridge takes the ROM's place at the next reset, an 8K one twice, and leaves it at the one after it is out.
    /// </summary>
    [TestMethod]
    public void Cartridge()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        byte[] rom = new byte[0x2000];
        rom[1] = 0x55;
        bus.CartridgeSlot.Insert(new(rom), "a.rom", "ROM");
        bus.Read(0x0001).Should().Be(0);
        bus.CartridgeSlot.ResetRequired.Should().BeTrue();
        machine.Reset();
        bus.CartridgeSlot.ResetRequired.Should().BeFalse();
        bus.Read(0x0001).Should().Be(0x55);
        bus.Read(0x2001).Should().Be(0x55);
        bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Cartridge);
        bus.CartridgeSlot.Eject().Should().BeTrue();
        machine.Reset();
        bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom);
        ((Action)(() => _ = new SpectrumCartridge(new byte[0x1000]))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The ROM takes what is typed: P is PRINT where a statement starts.
    /// </summary>
    [TestMethod]
    public void RomRunsBasic()
    {
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, SpectrumMameTraces.LoadRoms());
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 120);
        foreach (char character in "p6*7\r") { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
        ScreenText(machine, 0).Should().Be("42");
        ScreenText(machine, 23).Should().Be("0 OK, 0:1");
    }

    /// <summary>
    ///  A program typed without a pause arrives whole. BASIC takes longer over each line as the screen fills, and a
    ///  48K machine loses keys only if it is full of long ones.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="lines">The program's lines.</param>
    /// <param name="text">What each is a REM of, up to its number.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K, 20, "0123456789 0123456789 012345 0123456789 0123456789 ")]
    [DataRow(SpectrumModel.Spectrum128, 8, "line ")]
    [DataRow(SpectrumModel.Plus2, 8, "line ")]
    [DataRow(SpectrumModel.Plus3, 8, "line ")]
    public void AProgramTypedWithoutAPauseArrives(SpectrumModel model, int lines, string text)
    {
        const byte Rem = 0xEA;
        SpectrumMachine machine = new(model, SpectrumMameTraces.LoadRoms(model));
        SpectrumBus bus = machine.Bus;
        machine.Run((ulong)bus.Ula.CyclesPerFrame * 150);

        // E is REM where a statement starts; the later ones choose BASIC in their menu, and have it typed.
        bool hasMenu = model != SpectrumModel.Spectrum48K;
        string typed = hasMenu ? "\u001F\r" : "";
        List<byte> expected = [];
        for (int line = 10; line < 10 + lines; line++)
        {
            string remark = text + line;
            typed += $"{line}{(hasMenu ? "rem " : "e")}{remark}\r";
            expected.AddRange([0, (byte)line, (byte)(remark.Length + 2), 0, Rem, .. Encoding.ASCII.GetBytes(remark), 0x0D]);
        }

        foreach (char character in typed) { bus.Typing.Type(character).Should().BeTrue(); }
        while (bus.Typing.IsActive) { machine.StepCycle(); }
        machine.Run((ulong)bus.Ula.CyclesPerFrame * 50);

        // From PROG to VARS, which BASIC keeps after the program.
        int start = Word(0x5C53);
        int end = Word(0x5C4B);
        Enumerable.Range(start, end - start).Select(address => bus.Read((ushort)address)).Should().Equal(expected);

        int Word(ushort address) => bus.Read(address) | (bus.Read((ushort)(address + 1)) << 8);
    }

    /// <summary>
    ///  A key queued behind ENTER waits while BASIC is busy, but not for ever, and not once a program runs, which may
    ///  look for keys itself. One pressed later doesn't wait.
    /// </summary>
    [TestMethod]
    public void TheKeyAfterEnterWaitsForBasicOnly()
    {
        const int Frame = 10;
        SpectrumKeyboard keyboard = new();
        bool isBusy = true;
        SpectrumTyping typing = new(keyboard, Frame) { IsBasicBusy = () => isBusy };
        TicksToKey().Should().Be((SpectrumTyping.EnterFrames + SpectrumTyping.LongestWaitFrames) * Frame);
        typing.Type('\r').Should().BeTrue();
        while (typing.IsActive) { typing.Tick(); }
        typing.Type('a').Should().BeTrue();
        typing.Tick();
        keyboard.IsDown(SpectrumKey.A).Should().BeTrue();
        while (typing.IsActive) { typing.Tick(); }
        isBusy = false;
        TicksToKey().Should().Be(SpectrumTyping.EnterFrames * Frame);

        // 10 GO TO 10, which is G, and RUN, which is R.
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, SpectrumMameTraces.LoadRoms());
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 120);
        foreach (char character in "10g10\rr\ra") { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.Pending > 1) { machine.StepCycle(); }
        machine.Run((ulong)(machine.Bus.Ula.CyclesPerFrame * (SpectrumTyping.EnterFrames + 1)));
        machine.Bus.Keyboard.IsDown(SpectrumKey.A).Should().BeTrue();

        int TicksToKey()
        {
            typing.Type('\r').Should().BeTrue();
            typing.Type('a').Should().BeTrue();
            while (!keyboard.IsDown(SpectrumKey.Enter)) { typing.Tick(); }
            while (keyboard.IsDown(SpectrumKey.Enter)) { typing.Tick(); }
            int ticks = 0;
            for (; !keyboard.IsDown(SpectrumKey.A); typing.Tick()) { ticks++; }
            while (typing.IsActive) { typing.Tick(); }
            return ticks;
        }
    }

    /// <summary>
    ///  Reads the characters on a row of the screen, told by their shapes in the ROM's set at $3D00.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="row">The row.</param>
    /// <returns>The characters, <c>?</c> for any other shape, without the spaces after them.</returns>
    internal static string ScreenText(SpectrumMachine machine, int row)
    {
        SpectrumBus bus = machine.Bus;
        return string.Concat(Enumerable.Range(0, 32).Select(column => (char)Enumerable.Range(' ', 96).FirstOrDefault(code =>
            Enumerable.Range(0, 8).All(line =>
                bus.Read((ushort)(0x4000 + SpectrumUla.BitmapAddress((row * 8) + line, column)))
                    == bus.BasicRom[0x3C00 + (code * 8) + line]), '?'))).TrimEnd();
    }

    private static int Dot(SpectrumUla ula, int x, int y)
    {
        byte[] pixels = new byte[ula.Width * ula.Height * 4];
        ula.Render(pixels, scanned: true);
        int offset = ((y * ula.Width) + x) * 4;
        return (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
    }

    private static SpectrumMachine Machine(SpectrumModel model = SpectrumModel.Spectrum48K) =>
        new(model, new SpectrumRoms(new byte[SpectrumRoms.RomSize]));

    // A machine about to run code, with the ULA at a T-state of its frame.
    private static SpectrumMachine MachineAt(int cycle, ushort address, params byte[] code)
    {
        SpectrumMachine machine = Machine();
        for (int i = 0; i < cycle; i++) { machine.Bus.Ula.Tick(); }
        for (int i = 0; i < code.Length; i++) { machine.Bus.Write((ushort)(address + i), code[i]); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = address, SP = 0xF000 };
        return machine;
    }
}
