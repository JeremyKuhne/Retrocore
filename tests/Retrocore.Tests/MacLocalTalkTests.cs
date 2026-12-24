// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  LocalTalk at the Macintosh's printer port: Apple's own driver in the ROMs, which finds a number for its computer
///  and exchanges packets with another's.
/// </summary>
[TestClass]
public sealed class MacLocalTalkTests
{
    private static readonly string[] s_modules = ["AppleTalkLink", "Mpp", "MppOpen", "Names"];

    /// <summary>
    ///  The driver opens, keeps the number it had, asks each time whether another has it, and closes.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("macplus")]
    [DataRow("macse")]
    [DataRow("macclassic")]
    public void OpensAlone(string id)
    {
        List<MacTestLocalTalk> cable = [];
        MacTestStation station = new(id, cable, s_modules);
        station.Calls.OpenAppleTalk(last: 0x31).Should().Be(0x31);
        byte[] asks = [0x31, 0x31, 0x81];
        station.Cable.Sent.Count(asks.SequenceEqual).Should().BeGreaterThan(19);
        station.Cable.Sent[^1][0].Should().Be(0xFF, "it asks all for a bridge");
        station.Calls.CloseAppleTalk();
        station.Checker.Unfinished.Distinct().Should().BeEmpty();
    }

    /// <summary>
    ///  Two that try the same number get different ones, and a packet goes from one to the other.
    /// </summary>
    [TestMethod]
    public void TwoGetTheirOwnNumbers()
    {
        List<MacTestLocalTalk> cable = [];
        MacTestStation first = new("macse", cable, s_modules);
        MacTestStation second = new("macclassic", cable, s_modules);
        second.Calls.OpenAppleTalk(last: 0x31).Should().Be(0x31);
        first.RunBeside(second);
        byte node = first.Calls.OpenAppleTalk(last: 0x31);
        node.Should().NotBe(0x31).And.BeInRange(1, 127);

        first.Calls.Register("One", socket: 200).Should().Be(0);
        second.RunBeside(first);
        second.Calls.Register("Two", socket: 201).Should().Be(0);
        second.Calls.Register("One", socket: 202).Should().Be(-1027, "the other has this name");
        second.Calls.LookUp("One").Should().Equal((node, 200));
        first.RunBeside(second);
        first.Calls.LookUp("Two").Should().Equal(((byte)0x31, 201));
        first.Calls.LookUp("Three").Should().BeEmpty();
        first.Checker.Unfinished.Distinct().Should().BeEmpty();
    }

    /// <summary>
    ///  The Macintosh Classic's ROM starts it from a server on the network: it finds the server by its name's type,
    ///  takes the startup blocks and the program from it, checks the program's digest and runs both.
    /// </summary>
    [TestMethod]
    public void ClassicStartsFromAServer()
    {
        string[] start = ["NetStart", "AppleTalkStart", "StartImage", "CLibrary"];
        List<MacTestLocalTalk> cable = [];
        MacTestStation station = new("macclassic", cable, [.. s_modules, .. start]);

        // A function that keeps its first argument, the call's number, that many bytes after $A78, and gives 0. The
        // program's last 16 bytes are the digest of all but its last 64.
        const int Scratch = 0xA78;
        byte[] program = new byte[10 * MacTestBootServer.BlockBytes];
        ((byte[])[0x20, 0x2F, 0, 4, 0x30, 0x7C, 0x0A, 0x78, 0x11, 0x80, 0, 0, 0x70, 0, 0x4E, 0x75]).CopyTo(program, 0);
        station.Calls.MakeDigest(program.AsSpan(0, program.Length - 64)).CopyTo(program, program.Length - 16);
        MacTestBootServer server = new(cable, program);
        station.Cable.Looking = server.Serve;

        // <NetStartSettings>: AppleTalk and the bit that turns the start on, and `PWD ` twice, for any program.
        MacintoshMachine machine = station.Machine;
        Span<byte> settings = machine.Bus.RealTimeClock.Ram;
        ((byte[])[0, 1, 0, 0x80]).CopyTo(settings[4..]);
        settings[0xAD] = (byte)'P';
        settings[0xBC] = (byte)'W';
        "D PWD "u8.CopyTo(settings[0x20..]);
        machine.Bus.Drives.Internal.Eject();
        machine.PressReset();
        station.Checker.Forget();
        station.Checker.RunFor(MacintoshMachine.ClocksPerSecond);
        MacSeRomSourceTests.RunToProgram(machine, station.Checker);

        // That was the server's program. The startup blocks are a loop, which only the interrupts leave.
        station.Checker.RunFor(MacintoshMachine.ClocksPerSecond);
        MacSeRomSourceTests.RunToProgram(machine, station.Checker);
        uint loop = machine.Processor.Registers.ProgramCounter;
        machine.Bus.Ram.Slice((int)loop - 2, 4).ToArray().Should().Equal(0x4C, 0x4B, 0x60, 0xFE);
        server.BlocksSent.Should().Be(10);
        machine.Bus.Ram.Slice(Scratch + 1, 2).ToArray()
            .Should().Equal([1, 2], "the ROM calls the program to start, and to make ready to mount");

        station.Checker.Unfinished.Should().BeEmpty();
        station.Checker.Returned.Should().Contain(
        [
            "FindServer", "AskServer", "TakeServerReply", "MakeImageRequest", "AskForBlocks", "FindMissingBlocks",
            "NoteBlock", "GetServerProgram", "CheckProgram", "GetProgram", "DoNetStartCall", "GetNetBlocks"
        ]);
    }
}
