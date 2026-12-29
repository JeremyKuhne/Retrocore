// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace's board without its ROM: memory, the port, the interrupt, and how the Z80 and the picture share the
///  RAM; and, with the ROM, typing and FORTH.
/// </summary>
[TestClass]
public class JupiterAceMachineTests
{
    // Where test programs run.
    private const ushort Program = 0x3C00;

    /// <summary>
    ///  The RAM that the picture shares has two addresses, the dictionary's four, and a RAM pack follows; the ROM and
    ///  empty addresses take no writes.
    /// </summary>
    [TestMethod]
    public void Memory()
    {
        byte[] rom = new byte[JupiterAceRoms.Size];
        rom[0x1234] = 0x5A;
        JupiterAceBus bus = new JupiterAceMachine(new(rom), 16).Bus;
        bus.Write(0x1234, 0);
        bus.Read(0x1234).Should().Be(0x5A);
        bus.AreaAt(0x1FFF).Should().Be(JupiterAceMemoryArea.Rom);

        bus.Write(0x2001, 0xA5);
        bus.Read(0x2401).Should().Be(0xA5);
        bus.AreaAt(0x27FF).Should().Be(JupiterAceMemoryArea.Screen);

        bus.Write(0x2C02, 0xC3);
        bus.Peek(0x2802).Should().Be(0xC3);
        bus.AreaAt(0x2FFF).Should().Be(JupiterAceMemoryArea.Characters);

        bus.Write(0x3003, 0x96);
        foreach (ushort address in (ReadOnlySpan<ushort>)[0x3003, 0x3403, 0x3803, 0x3C03])
        {
            bus.Read(address).Should().Be(0x96);
            bus.AreaAt(address).Should().Be(JupiterAceMemoryArea.Ram);
        }

        bus.Write(0x7FFF, 0x69);
        bus.Read(0x7FFF).Should().Be(0x69);
        bus.AreaAt(0x7FFF).Should().Be(JupiterAceMemoryArea.RamPack);
        bus.AreaAt(0x8000).Should().Be(JupiterAceMemoryArea.Empty);
        ((Action)(() => _ = new JupiterAceMachine(new(rom), 8))).Should().Throw<ArgumentOutOfRangeException>();
        ((Action)(() => _ = new JupiterAceRoms(new byte[0x1000]))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Reading the characters' RAM gives its byte with address lines 3 to 9 mixed in, and an empty address the code
    ///  and the dots that the picture's counters are at.
    /// </summary>
    [TestMethod]
    public void UndrivenBus()
    {
        JupiterAceBus bus = Machine("").Bus;
        bus.Write(0x2C08, 0x40);
        bus.Read(0x2C08).Should().Be(0x41);

        bus.Read(0x8000).Should().Be(0);
        bus.Write(0x2400, 0x41);
        bus.Write(0x2C00 + (0x41 * 8), 0x18);
        bus.Read(0x8000).Should().Be(0x59);
    }

    /// <summary>
    ///  An even port reads the keys of the half-rows its high byte selects and lets the loudspeaker go; writing it
    ///  pushes the loudspeaker and sets the tape's level. An odd one does nothing.
    /// </summary>
    [TestMethod]
    public void Port()
    {
        JupiterAceBus bus = Machine("").Bus;
        bus.In(0x00FE).Should().Be(0x1F);
        bus.Keyboard.SetKey(JupiterAceKey.Shift, down: true);
        bus.Keyboard.SetKey(JupiterAceKey.V, down: true);
        bus.In(0xFEFE).Should().Be(0x1E);
        bus.In(0x7FFE).Should().Be(0x0F);
        bus.In(0xFDFE).Should().Be(0x1F);
        bus.In(0x0000).Should().Be(0x0E);
        bus.Keyboard.ReleaseAll();
        bus.In(0x00FE).Should().Be(0x1F);

        bus.Out(0xFEFE, 0x08);
        (bus.Audio.Speaker, bus.TapeLevel).Should().Be((true, true));
        bus.In(0x00FF);
        bus.Out(0x00FF, 0);
        (bus.Audio.Speaker, bus.TapeLevel).Should().Be((true, true));
        bus.In(0x00FE);
        (bus.Audio.Speaker, bus.TapeLevel).Should().Be((false, true));
        bus.Out(0x00FE, 0xF7);
        (bus.Audio.Speaker, bus.TapeLevel).Should().Be((true, false));
    }

    /// <summary>
    ///  INT is low for the eight lines from 248, once in each picture of 312 lines of 208 T-states.
    /// </summary>
    [TestMethod]
    public void Interrupt()
    {
        JupiterAceMachine machine = Machine("18 FE");
        List<ulong> edges = [];
        bool last = false;
        while (edges.Count < 4)
        {
            machine.StepCycle();
            if (machine.Bus.Video.InterruptRequest == last) { continue; }
            last = !last;
            edges.Add(machine.Clock);
        }

        edges.Should().Equal(248 * 208, 256 * 208, (312 + 248) * 208, (312 + 256) * 208);
    }

    /// <summary>
    ///  The Z80 waits for the picture at the addresses with A10 set: a read that starts in a line's T-state waits until
    ///  the counters have read the line's 32 characters, or not at all after that or at the other addresses.
    /// </summary>
    /// <param name="address">The address read.</param>
    /// <param name="cycle">The T-state of a line that the read's T1 is in.</param>
    /// <param name="waits">The wait states.</param>
    [TestMethod]
    [DataRow(0x2400, 0, 127)]
    [DataRow(0x2FFF, 100, 27)]
    [DataRow(0x2400, 126, 1)]
    [DataRow(0x2400, 127, 0)]
    [DataRow(0x2400, 206, 0)]
    [DataRow(0x2400, 207, 128)]
    [DataRow(0x2000, 0, 0)]
    [DataRow(0x2800, 0, 0)]
    [DataRow(0x3C00, 0, 0)]
    public void WaitsForThePicture(int address, int cycle, int waits)
    {
        // LD A,(HL), whose read starts after the four T-states of its fetch.
        JupiterAceMachine machine = Machine("7E");
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x1000, HL = (ushort)address };
        MoveTo(machine, 10, cycle - 4);
        machine.Processor.Registers = machine.Processor.Registers with { PC = Program };
        machine.StepInstruction().Cycles.Should().Be((ulong)(7 + waits));
    }

    /// <summary>
    ///  Below the text the picture leaves the RAM to the Z80.
    /// </summary>
    [TestMethod]
    public void NoWaitsBelowTheText()
    {
        JupiterAceMachine machine = Machine("7E");
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x1000, HL = 0x2400 };
        MoveTo(machine, 192, 0);
        machine.Processor.Registers = machine.Processor.Registers with { PC = Program };
        machine.StepInstruction().Cycles.Should().Be(7);
    }

    /// <summary>
    ///  A read that doesn't wait puts its byte on the screen in place of the character loaded meanwhile; the picture
    ///  from the RAM alone doesn't have it.
    /// </summary>
    /// <param name="address">The address read.</param>
    /// <param name="cycle">The T-state of line 10 that the read's T1 is in.</param>
    /// <param name="column">The first column that shows the byte.</param>
    /// <param name="columns">The columns that do.</param>
    [TestMethod]
    [DataRow(0x23FF, 40, 0, 0)]
    [DataRow(0x23FF, 41, 10, 1)]
    [DataRow(0x23FF, 42, 10, 1)]
    [DataRow(0x23FF, 43, 0, 0)]
    [DataRow(0x2BFF, 42, 10, 1)]
    [DataRow(0x27FF, 42, 0, 0)]
    [DataRow(0x27FF, -1, 0, 32)]
    [DataRow(0x3FFF, 42, 0, 0)]
    public void Snow(int address, int cycle, int column, int columns)
    {
        const byte Value = 0x3C;
        JupiterAceMachine machine = Machine("7E");
        machine.Bus.Video.Screen.Fill(0x20);
        machine.Bus.Video.Screen[0x3FF] = Value;
        machine.Bus.Video.Characters[0x3FF] = Value;
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x1000, HL = (ushort)address };
        MoveTo(machine, 10, cycle - 4);
        machine.Processor.Registers = machine.Processor.Registers with { PC = Program };
        machine.StepInstruction();
        MoveTo(machine, 11, 0);

        string expected = new('.', 256);
        for (int i = column; i < column + columns; i++)
        {
            expected = expected.Remove(i * 8, 8).Insert(i * 8, "..####..");
        }

        Row(scanned: true).Should().Be(expected);
        Row(scanned: false).Should().Be(new string('.', 256));

        string Row(bool scanned)
        {
            IEnumerable<int> dots = Enumerable.Range(0, 256);
            return new([.. dots.Select(x => Pixel(machine.Bus.Video, scanned, x, 10) ? '#' : '.')]);
        }
    }

    /// <summary>
    ///  An opcode's fetch from the RAM gives it back before its T3, a T-state sooner than a read.
    /// </summary>
    /// <param name="cycle">The T-state of line 10 that the fetch's T1 is in.</param>
    /// <param name="shows">Whether the character loaded in T-state 43 shows the opcode, a NOP.</param>
    [TestMethod]
    [DataRow(41, false)]
    [DataRow(42, true)]
    [DataRow(43, false)]
    public void FetchSnow(int cycle, bool shows)
    {
        JupiterAceMachine machine = Machine("");
        machine.Bus.Video.Screen.Fill(0x20);
        machine.Bus.Video.Screen[0x3FF] = 0;
        machine.Bus.Video.Characters.Fill(0xFF);
        MoveTo(machine, 10, cycle);
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x23FF };
        machine.StepInstruction();
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x1000 };
        machine.Run(JupiterAceVideo.CyclesPerLine);
        Pixel(machine.Bus.Video, scanned: true, 80, 10).Should().Be(!shows);
    }

    /// <summary>
    ///  A reset lets go of the key being typed, and the keys after it wait for the ROM to clear the variable that said
    ///  it took them, and to set it again.
    /// </summary>
    [TestMethod]
    public void ResetReleasesTypedKey()
    {
        JupiterAceMachine machine = Machine("18 FE");
        machine.Bus.Typing.Type('+').Should().BeTrue();
        machine.Bus.Typing.Type('B').Should().BeTrue();
        while (!machine.Bus.Keyboard.IsDown(JupiterAceKey.K)) { machine.StepCycle(); }
        machine.Bus.Keyboard.IsDown(JupiterAceKey.SymbolShift).Should().BeTrue();
        machine.Reset();
        machine.Bus.Keyboard.Read(0).Should().Be(0x1F);
        machine.Bus.Typing.Pending.Should().Be(1);

        const int Frames = 20;
        ref byte state = ref machine.Bus.Ram[0x28];
        state = 1;
        machine.Reset();
        machine.Run(Frames * JupiterAceVideo.FrameCycles);
        machine.Bus.Typing.Pending.Should().Be(1);
        state = 0;
        machine.Run(1);
        state = 1;
        machine.Run(Frames * JupiterAceVideo.FrameCycles);
        machine.Bus.Typing.Pending.Should().Be(0);
    }

    /// <summary>
    ///  The ROM starts with the RAM it should find, and takes a word's definition whose text has every character
    ///  of the keyboard but the quotation mark that ends it, which come out on the screen.
    /// </summary>
    /// <param name="pack">The RAM pack in KB.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(16)]
    [DataRow(48)]
    public void ForthRunsWhatIsTyped(int pack)
    {
        const string Line =
            "abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789 "
                + "!@#$%&'()_<>;+-=^:`?/*,.[]{}|\\~\u007F";

        JupiterAceMachine machine = new(JupiterAceMameTraces.LoadRomsOrBuild(), pack);
        Type(machine, $": hi cr .\" {Line}\" cr ;\nhi 15384 @ u.\n");
        string screen = string.Join('\n', Screen(machine));
        screen.Should().Contain(string.Join('\n', Line.Chunk(32).Select(part => new string(part).TrimEnd())) + "\n");
        screen.Should().Contain($"u. {(0x4000 + (pack * 0x400)) & 0xFFFF}  OK");
    }

    /// <summary>
    ///  Types text and waits until it is taken and FORTH has done with it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    internal static void Type(JupiterAceMachine machine, string text)
    {
        foreach (char character in text)
        {
            ((IKeyboard)machine).Type(character).Should().BeTrue($"'{character}' has a key");
        }

        ulong limit = machine.Clock + (100ul * JupiterAceMachine.ClockHertz);
        while (machine.Bus.Typing.Pending > 0)
        {
            machine.Clock.Should().BeLessThan(limit, "the keys are typed");
            machine.StepCycle();
        }

        machine.Run(JupiterAceMachine.ClockHertz);
    }

    /// <summary>
    ///  Gets the text of the screen's rows.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The rows, with no spaces at their ends.</returns>
    internal static string[] Screen(JupiterAceMachine machine)
    {
        byte[] codes = machine.Bus.Video.Screen[..(JupiterAceVideo.Columns * JupiterAceVideo.Rows)].ToArray();
        return
        [
            .. codes.Chunk(JupiterAceVideo.Columns).Select(row =>
                Encoding.ASCII.GetString([.. row.Select(code => (byte)Math.Max(' ', code & 0x7F))]).TrimEnd())
        ];
    }

    /// <summary>
    ///  Gets a dot of the picture's text.
    /// </summary>
    /// <param name="video">The picture.</param>
    /// <param name="scanned">Whether to look at what the television shows.</param>
    /// <param name="x">The dot, 0 to 255.</param>
    /// <param name="y">The line, 0 to 191.</param>
    /// <returns>Whether it is white.</returns>
    internal static bool Pixel(JupiterAceVideo video, bool scanned, int x, int y)
    {
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned);
        int place = ((y + JupiterAceVideo.TopBorder) * video.Width) + x + JupiterAceVideo.SideBorder;
        return pixels[place * 4] != 0;
    }

    // A machine with a ROM of NOPs and a program at the start of its RAM.
    private static JupiterAceMachine Machine(string program)
    {
        JupiterAceMachine machine = new(new(new byte[JupiterAceRoms.Size]));
        byte[] bytes = Convert.FromHexString(program.Replace(" ", ""));
        bytes.CopyTo(machine.Bus.Ram);
        machine.Processor.Registers = machine.Processor.Registers with { PC = Program };
        return machine;
    }

    // Runs the ROM's NOPs, of four T-states, until the picture's counters are at a T-state with the Z80 between
    // instructions; additions of seven and an increment of six come first where four don't divide the way there.
    private static void MoveTo(JupiterAceMachine machine, int line, int cycle)
    {
        int target = (line * JupiterAceVideo.CyclesPerLine) + cycle;
        JupiterAceVideo video = machine.Bus.Video;
        int Left() => target - (video.Line * JupiterAceVideo.CyclesPerLine) - video.Cycle;
        byte[][] first = [[], [0xC6, 0, 0xC6, 0, 0xC6, 0], [0x03], [0xC6, 0]];
        first[Left() & 3].CopyTo(machine.Bus.Ram[0x100..]);
        ushort start = (ushort)(Program + 0x100);
        machine.Processor.Registers = machine.Processor.Registers with { PC = start };
        for (int end = start + first[Left() & 3].Length; machine.Processor.Registers.PC != end;)
        {
            machine.StepInstruction();
        }

        while (Left() > 0)
        {
            machine.Processor.Registers = machine.Processor.Registers with { PC = 0x1000 };
            machine.StepInstruction();
        }

        Left().Should().Be(0);
    }
}
