// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoEthernet"/> under ROM0's Ethernet task, against the <i>Alto Hardware Manual</i>'s section 7: a program
///  gives <c>SIO</c> its command and the microcode posts the result in page 1.
/// </summary>
[TestClass]
public class AltoEthernetTests
{
    // Page 1 (section 7.1).
    private const int PostLocation = 0x180;
    private const int InterruptBits = 0x181;
    private const int EndCount = 0x182;
    private const int LoadLocation = 0x183;
    private const int InputCount = 0x184;
    private const int InputPointer = 0x185;
    private const int OutputCount = 0x186;
    private const int OutputPointer = 0x187;
    private const int HostLocation = 0x188;

    // DASTART, 420B, and WW, 452B.
    private const int DisplayStart = 0x110;
    private const int WaitingInterrupts = 0x12A;

    private const int OutputBuffer = 0x1000;
    private const int InputBuffer = 0x2000;

    // SIO's commands.
    private const ushort StartOutput = 1;
    private const ushort StartInput = 2;
    private const ushort ResetInterface = 3;

    // The microcode's status in the left byte, and the interface's, 377B when all is well, in the right one.
    private const int InputDone = 0x00FF;
    private const int OutputDone = 0x01FF;
    private const int InputOverrun = 2;
    private const int LoadOverflow = 3;
    private const int ZeroLength = 4;
    private const int WasReset = 5;

    // A packet's bits at 340 ns each, in cycles, and more for the microcode to start and post it.
    private const int PacketCycles = 40_000;

    /// <summary>
    ///  A packet goes from one Alto's memory to another's, whether it is shorter or longer than the 16-word buffer.
    /// </summary>
    /// <param name="words">The packet's length.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(14)]
    [DataRow(15)]
    [DataRow(16)]
    [DataRow(17)]
    [DataRow(32)]
    [DataRow(266)]
    public void SendsAndReceives(int words)
    {
        AltoTestEther ether = new();
        AltoMachine sender = Start(host: 0x11, ether);
        AltoMachine receiver = Start(host: 0x22, ether);
        ushort[] packet = Packet(words, destination: 0x22, source: 0x11);

        Listen(receiver, count: 300);
        AltoDisplayTests.RunFor(receiver, 1_000);
        Send(sender, packet).Should().Be(OutputDone);
        sender.Memory.Bank(0)[EndCount].Should().Be(0);
        ether.Sent.Should().ContainSingle().Which.Should().Equal(packet);

        WaitForPost(receiver).Should().Be(InputDone);
        Span<ushort> memory = receiver.Memory.Bank(0);
        memory[EndCount].Should().Be((ushort)(300 - words));
        memory.Slice(InputBuffer, words).ToArray().Should().Equal(packet);
        memory[InputBuffer + words].Should().Be(0, "the checksum stays behind");
    }

    /// <summary>
    ///  The bits take 340 ns each: a packet of n words is on the cable for its sync bit, its words and its checksum.
    /// </summary>
    [TestMethod]
    public void SendsAtThreeMegabits()
    {
        AltoMachine alto = Start(host: 0x11, new AltoTestEther());
        AltoEthernet board = AltoTestEther.Board(alto);
        SetOutput(alto, Packet(100, destination: 0, source: 0x11));
        Give(alto, StartOutput);
        int cycles = 0;
        for (int i = 0; i < PacketCycles; i++)
        {
            alto.Step();
            cycles += board.Transmitting ? 1 : 0;
        }

        cycles.Should().BeCloseTo((1 + (101 * 16)) * 2, 2);
    }

    /// <summary>
    ///  The microcode takes packets for its host, broadcasts, and with EHLOC 0 all packets, and lets the others go by.
    /// </summary>
    /// <param name="destination">The packet's destination.</param>
    /// <param name="filter">EHLOC.</param>
    /// <param name="accepted">Whether it is taken.</param>
    [TestMethod]
    [DataRow(0x22, 0x22, true)]
    [DataRow(0x00, 0x22, true)]
    [DataRow(0x23, 0x22, false)]
    [DataRow(0x23, 0x00, true)]
    public void FiltersAddresses(int destination, int filter, bool accepted)
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        Listen(alto, count: 300);
        alto.Memory.Bank(0)[HostLocation] = (ushort)filter;
        AltoDisplayTests.RunFor(alto, 1_000);
        ether.Send(Packet(40, destination, source: 0x11));
        AltoDisplayTests.RunFor(alto, PacketCycles);
        alto.Memory.Bank(0)[PostLocation].Should().Be((ushort)(accepted ? InputDone : 0));

        // A packet for this host after one for another is taken.
        if (!accepted)
        {
            ushort[] packet = Packet(20, destination: 0x22, source: 0x11);
            ether.Send(packet);
            WaitForPost(alto).Should().Be(InputDone);
            alto.Memory.Bank(0).Slice(InputBuffer, 20).ToArray().Should().Equal(packet);
        }
    }

    /// <summary>
    ///  Packets one after another all arrive when the program starts the receiver again after each.
    /// </summary>
    [TestMethod]
    public void ReceivesOneAfterAnother()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        for (int i = 0; i < 5; i++)
        {
            Listen(alto, count: 300);
            AltoDisplayTests.RunFor(alto, 1_000);
            ushort[] packet = Packet(30 + i, destination: 0x22, source: 0x11 + i);
            ether.Send(packet);
            WaitForPost(alto).Should().Be(InputDone);
            alto.Memory.Bank(0).Slice(InputBuffer, packet.Length).ToArray().Should().Equal(packet);
        }
    }

    /// <summary>
    ///  A receiver started while a packet passes waits for the next one.
    /// </summary>
    [TestMethod]
    public void WaitsForSilence()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        ether.Send(Packet(100, destination: 0x22, source: 0x11));
        AltoDisplayTests.RunFor(alto, 1_000);
        Listen(alto, count: 300);
        AltoDisplayTests.RunFor(alto, PacketCycles);
        alto.Memory.Bank(0)[PostLocation].Should().Be(0);

        ushort[] packet = Packet(10, destination: 0x22, source: 0x12);
        ether.Send(packet);
        WaitForPost(alto).Should().Be(InputDone);
        alto.Memory.Bank(0).Slice(InputBuffer, 10).ToArray().Should().Equal(packet);
    }

    /// <summary>
    ///  A packet longer than the buffer posts an input buffer overrun, status 2.
    /// </summary>
    [TestMethod]
    public void PostsAnOverrun()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        Listen(alto, count: 10);
        AltoDisplayTests.RunFor(alto, 1_000);
        ether.Send(Packet(100, destination: 0x22, source: 0x11));
        (WaitForPost(alto) >> 8).Should().Be(InputOverrun);
        alto.Memory.Bank(0)[InputBuffer + 10].Should().Be(0);
    }

    /// <summary>
    ///  A second packet that comes before the task has posted the first changes neither its words nor its status.
    /// </summary>
    [TestMethod]
    public void KeepsAPacketUntilItsPost()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        AltoEthernet board = AltoTestEther.Board(alto);
        board.Execute(new(AltoTasks.Ethernet, 0, 0, 0xE), 0xFFFF);
        ushort[] first = Packet(6, destination: 0x22, source: 0x11);
        ether.Send(first);
        ether.Send(Packet(5, destination: 0x22, source: 0x12));
        RunBoard(board, 2_000);
        List<ushort> words = ReadWords(board, first.Length);
        words.Should().Equal(first);
        RunBoard(board, 10);

        // Only the checksum word is left, and the packet is done and good: no data late, checksum or incomplete bit.
        (board.Status & 0xFF).Should().Be(InputDone & 0xFF);
        board.NextModifier(new(AltoTasks.Ethernet, 0, 0, 0xC)).Should().Be(4, "NEXT[7]: a post");
    }

    /// <summary>
    ///  A packet whose words come faster than the Ethernet task can take them posts data late, S[10] = 0. The buffer's
    ///  15 words and the write latch's are the packet's first; the words that came after are lost.
    /// </summary>
    [TestMethod]
    public void PostsDataLate()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        AltoEthernet board = AltoTestEther.Board(alto);
        AltoTaskFunctions start = new(AltoTasks.Ethernet, 0, 0, 0xE);
        board.Execute(start, 0xFFFF);
        ushort[] packet = Packet(40, destination: 0x22, source: 0x11);
        ether.Send(packet);
        RunBoard(board, 2_000);
        (board.Status & 0x20).Should().Be(0);
        board.NextModifier(new(AltoTasks.Ethernet, 0, 0, 0xC)).Should().Be(4, "NEXT[7]: a post");
        ReadWords(board, 16).Should().Equal(packet[..16]);
    }

    /// <summary>
    ///  A reset posts status 5, with the interface's status as it was: an input command and an output command.
    /// </summary>
    [TestMethod]
    public void Resets()
    {
        AltoMachine alto = Start(host: 0x22, new AltoTestEther());
        Command(alto, ResetInterface);
        WaitForPost(alto).Should().Be((WasReset << 8) | 0xF9);

        // From listening too, and the interface is then ready to send.
        Listen(alto, count: 300);
        AltoDisplayTests.RunFor(alto, 1_000);
        alto.Memory.Bank(0)[PostLocation].Should().Be(0);
        Command(alto, ResetInterface);
        WaitForPost(alto).Should().Be((WasReset << 8) | 0xF9);
        Send(alto, Packet(20, destination: 0, source: 0x22)).Should().Be(OutputDone);
    }

    /// <summary>
    ///  An output of no words posts status 4.
    /// </summary>
    [TestMethod]
    public void RefusesNoWords()
    {
        AltoMachine alto = Start(host: 0x22, new AltoTestEther());
        SetOutput(alto, []);
        Command(alto, StartOutput);
        (WaitForPost(alto) >> 8).Should().Be(ZeroLength);
    }

    /// <summary>
    ///  Completion interrupts on EBLOC's channels: they are ORed into NWW, which the emulator moves to
    ///  WW, as no channel is active.
    /// </summary>
    [TestMethod]
    public void Interrupts()
    {
        AltoMachine alto = Start(host: 0x22, new AltoTestEther());
        alto.Memory.Bank(0)[InterruptBits] = 0x0040;
        Command(alto, ResetInterface);
        WaitForPost(alto);
        AltoDisplayTests.RunFor(alto, 1_000);
        alto.Memory.Bank(0)[WaitingInterrupts].Should().Be(0x0040);
    }

    /// <summary>
    ///  After a collision the microcode waits a random time and sends again; each collision shifts a one into ELLOC, and
    ///  the 16th gives up with status 3.
    /// </summary>
    /// <param name="collisions">How many times the packet collides.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(3)]
    [DataRow(16)]
    public void SendsAgainAfterCollisions(int collisions)
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x11, ether);
        ushort[] packet = Packet(60, destination: 0, source: 0x11);
        SetOutput(alto, packet);
        Command(alto, StartOutput);
        Span<ushort> memory = alto.Memory.Bank(0);
        AltoEthernet board = AltoTestEther.Board(alto);
        int seen = 0;
        bool sending = false;

        // The longest wait is 255 countdown ticks of a scan line each.
        for (int i = 0; i < 20 * 256 * AltoDisplay.CyclesPerLine && memory[PostLocation] == 0; i++)
        {
            alto.Step();
            bool now = board.Transmitting;
            if (now && !sending && seen < collisions)
            {
                seen++;
                board.Collide();
            }

            sending = now;
        }

        seen.Should().Be(collisions);
        if (collisions == 16)
        {
            (memory[PostLocation] >> 8).Should().Be(LoadOverflow);
            memory[LoadLocation].Should().Be(0xFFFF);
            ether.Sent.Should().BeEmpty();
        }
        else
        {
            memory[PostLocation].Should().Be(OutputDone);
            memory[LoadLocation].Should().Be((ushort)((1 << (collisions + 1)) - 1), "it starts at 1 (7.3) and each collision shifts in a one");
            ether.Sent.Should().ContainSingle().Which.Should().Equal(packet);
        }
    }

    /// <summary>
    ///  While the transmitter counts down, the receiver listens if EICLOC isn't 0: a packet that comes then is received
    ///  in place of the transmission.
    /// </summary>
    [TestMethod]
    public void ReceivesUnderTheTransmitter()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x11, ether);
        Span<ushort> memory = alto.Memory.Bank(0);
        memory[InputCount] = 300;
        memory[InputPointer] = InputBuffer;
        SetOutput(alto, Packet(60, destination: 0, source: 0x11));

        // The interval is the clock's bits, all ones, that ELLOC has.
        memory[LoadLocation] = 0x7F;
        alto.Engine.R[31] = 0xFFFF;
        ushort[] packet = Packet(25, destination: 0x11, source: 0x22);
        Command(alto, StartOutput);
        AltoDisplayTests.RunFor(alto, 1_000);
        ether.Send(packet);
        WaitForPost(alto).Should().Be(InputDone);
        memory.Slice(InputBuffer, 25).ToArray().Should().Equal(packet);
        ether.Sent.Should().ContainSingle("the transmission is forgotten");
    }

    /// <summary>
    ///  <c>SIO</c> returns the host address in AC0[8-15], and 377B without the board, and AC0[0] = 0.
    /// </summary>
    [TestMethod]
    public void SioReturnsTheHostAddress()
    {
        AltoMachine alto = Start(host: 0x22, ether: null);
        Command(alto, command: 0);
        (alto.Engine.R[3] & 0x80FF).Should().Be(0x22);

        AltoMachine without = AltoDisplayTests.StartIdle();
        AltoDisplayTests.RunFor(without, 2_000);
        Command(without, command: 0);
        (without.Engine.R[3] & 0x80FF).Should().Be(0xFF);
    }

    /// <summary>
    ///  <c>SIO</c> with AC0[0] on boots the machine through the Ethernet board, and does nothing without one.
    /// </summary>
    /// <param name="fitted">Whether the board is fitted.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void SioBoots(bool fitted)
    {
        AltoMachine alto = AltoDisplayTests.StartIdle(hostAddress: fitted ? 0x22 : null);
        AltoDisplayTests.RunFor(alto, 2_000);
        alto.Memory.Bank(0)[DisplayStart] = 0x1234;
        alto.BootKeys = [AltoKey.Backspace];
        Command(alto, 0x8000);

        // Booting turns the display off (3.3).
        alto.Memory.Bank(0)[DisplayStart].Should().Be((ushort)(fitted ? 0 : 0x1234));
        alto.Keyboard.IsDown(AltoKey.Backspace).Should().BeFalse("only the button's boot has keys held");
    }

    /// <summary>
    ///  With BS down, booting waits for a Breath-of-Life packet (type 602B) to host 377B, puts it at location 1 and
    ///  starts it at 3 (section 3.3).
    /// </summary>
    [TestMethod]
    public void BootsFromTheEthernet()
    {
        AltoTestEther ether = new();
        AltoMachine alto = Start(host: 0x22, ether);
        alto.Keyboard.Press(AltoKey.Backspace);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 20_000);

        // A packet of another type is passed over.
        ushort[] packet = new ushort[256];
        packet[0] = 0xFF01;
        packet[1] = 0x0200;
        packet[2] = 0x0100;
        ether.Send(packet);
        AltoDisplayTests.RunFor(alto, PacketCycles);
        alto.Memory.Bank(0)[0x3000].Should().Be(0);

        // 3: LDA 0 6; 4: STA 0 @7 (with 7 pointing at 30000B); 5: JMP .
        ushort[] breath = new ushort[256];
        breath[0] = 0xFF01;
        breath[1] = 0x0182;
        breath[2] = 0x2006;
        breath[3] = 0x4407;
        breath[4] = 0x0100;
        breath[5] = 0x1357;
        breath[6] = 0x3000;
        ether.Send(breath);
        AltoDisplayTests.RunFor(alto, PacketCycles);
        alto.Memory.Bank(0)[0x3000].Should().Be(0x1357);
    }

    // Runs the board while its task doesn't run.
    private static void RunBoard(AltoEthernet board, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            board.BeginCycle(AltoTasks.Emulator);
            board.EndCycle(refreshWakeup: false);
        }
    }

    // Takes words from the buffer as the task does, with EIDFCT.
    private static List<ushort> ReadWords(AltoEthernet board, int count)
    {
        AltoTaskFunctions read = new(AltoTasks.Ethernet, AltoBusSource.TaskSpecific4, 0, 0);
        List<ushort> words = [];
        for (int i = 0; i < count; i++)
        {
            board.BeginCycle(AltoTasks.Ethernet);
            ushort word = board.ReadBus(read);
            words.Add(word);
            board.Execute(read, word);
            board.EndCycle(refreshWakeup: false);
            RunBoard(board, 3);
        }

        return words;
    }

    private static AltoMachine Start(int host, AltoTestEther? ether)
    {
        AltoMachine alto = AltoDisplayTests.StartIdle(hostAddress: host);
        ether?.Connect(alto);
        AltoDisplayTests.RunFor(alto, 2_000);
        alto.Memory.Bank(0)[HostLocation] = (ushort)host;
        return alto;
    }

    // SIO with AC0, and time for the emulator to do it.
    private static void Command(AltoMachine alto, ushort command)
    {
        Give(alto, command);
        AltoDisplayTests.RunFor(alto, 300);
    }

    // The program is in JMP .; after it go an SIO and another JMP ., and it jumps to the SIO.
    private static void Give(AltoMachine alto, ushort command)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        memory[PostLocation] = 0;
        int waiting = AltoDisplayTests.Idle;
        while (memory[waiting] != 0x0100)
        {
            waiting++;
        }

        memory[waiting + 1] = 0x6204;
        memory[waiting + 2] = 0x0100;
        alto.Engine.R[3] = command;
        memory[waiting] = 0x0101;
    }

    private static void SetOutput(AltoMachine alto, ushort[] packet)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        packet.CopyTo(memory[OutputBuffer..]);
        memory[LoadLocation] = 0;
        memory[OutputCount] = (ushort)packet.Length;
        memory[OutputPointer] = OutputBuffer;
    }

    private static int Send(AltoMachine alto, ushort[] packet)
    {
        SetOutput(alto, packet);
        Command(alto, StartOutput);
        return WaitForPost(alto);
    }

    private static void Listen(AltoMachine alto, int count)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        memory.Slice(InputBuffer, 400).Clear();
        memory[InputCount] = (ushort)count;
        memory[InputPointer] = InputBuffer;
        Command(alto, StartInput);
    }

    private static int WaitForPost(AltoMachine alto)
    {
        for (int i = 0; i < PacketCycles && alto.Memory.Bank(0)[PostLocation] == 0; i++)
        {
            alto.Step();
        }

        return alto.Memory.Bank(0)[PostLocation];
    }

    private static ushort[] Packet(int words, int destination, int source)
    {
        ushort[] packet = new ushort[words];
        for (int i = 0; i < words; i++)
        {
            packet[i] = (ushort)((i * 0x9E37) ^ (source << 5));
        }

        packet[0] = (ushort)((destination << 8) | source);
        return packet;
    }
}
