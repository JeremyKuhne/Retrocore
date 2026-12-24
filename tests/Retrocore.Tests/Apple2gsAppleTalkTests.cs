// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's AppleTalk calls, made as a program makes them.
/// </summary>
/// <remarks>
///  <para>
///   The machine is node 5 of a network without other machines: nobody answers, so only packets for all go out. The
///   packets of others are put where the interrupts put them. The names of the calls are those of the <em>AppleShare
///   Programmer's Guide</em>. The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsAppleTalkTests
{
    // The calls.
    private const byte Init = 0x01, GetInfo = 0x02, GetGlobal = 0x03, InstallTimer = 0x04, RemoveTimer = 0x05;
    private const byte OpenSocket = 0x0B, CloseSocket = 0x0C, SendDatagram = 0x0D, RegisterName = 0x0E;
    private const byte RemoveName = 0x0F, LookupName = 0x10, ConfirmName = 0x11, SendATPReq = 0x12;
    private const byte CancelATPReq = 0x13, OpenATPSocket = 0x14, CloseATPSocket = 0x15, GetATPReq = 0x16;
    private const byte SendATPResp = 0x17, RelATPCB = 0x19, LAPWrite = 0x07, CancelTimer = 0x45, NBPKill = 0x46;

    // The results.
    private const ushort Good = 0, UnknownCall = 0x0101, NoTimer = 0x0103, NoPacket = 0x0201;
    private const ushort NoAnswer = 0x0204, RequestTooLong = 0x0501;
    private const ushort NotOpen = 0x0302, InUse = 0x0303, BadSocket = 0x0304, TooLong = 0x0305;
    private const ushort NameExists = 0x0402, NoName = 0x0403, BadName = 0x0406;
    private const ushort TimerCancelled = 0x0106, BadKind = 0x0205, LookupCancelled = 0x0409, NoLookup = 0x040A;
    private const ushort NoTransaction = 0x0503, NoResponse = 0x0508, SocketClosed = 0x0509, Busy = 0x05FF;

    // The node of this machine, the one that stands for all, and the link's kinds of packets.
    private const byte Node = 5, Everyone = 0xFF, Datagram = 1, LongDatagram = 2, Enquiry = 0x81, Request = 0x84;

    // The memory of the tests: a program's routine and its count, the buffers, a second list and a name.
    private const ushort Routine = 0x2000, Count = 0x2010, Buffers = 0x2100, ResponseBuffer = 0x2180, Data = 0x2200;
    private const ushort Received = 0x2800, OtherList = 0x2F00, Outcome = 0x2F80;
    private const ushort Name = 0x3000;

    /// <summary>
    ///  <c>Init</c> asks for the node's number 20 times, each with 32 tries, and then for a bridge. It keeps the number
    ///  for the next start. ROM 03 gives the number in <c>GetInfo</c> too, as the guide says, and the others do not.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void InitFindsANumber(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        List<byte[]> frames = Frames(sent);
        frames.Should().HaveCount(20 * 32 + 2);
        frames[..640].Should().OnlyContain(frame => frame.SequenceEqual(new byte[] { Node, Node, Enquiry }));
        frames[640].Should().Equal(Everyone, Node, Request);
        frames[641].Should().Equal(Everyone, Node, Datagram, 0, 6, 1, 1, 5, 1);

        (ushort result, byte[] list) = Call(machine, GetInfo, new byte[12]);
        result.Should().Be(Good);
        byte[] expected = version == Apple2gsRomVersion.Rom03
            ? [0xA8, 0xC2, 0, 0, 0, 0, 0, 0, 0x20, 0x10, Node, 0]
            : [0xA8, 0xC7, 0, 0, 0, 0, 0, 0, 0x10, 0, 0, 0];

        list.Should().Equal(expected);
        SettingsOf(machine)[NodeSetting].Should().Be(Node);
    }

    /// <summary>
    ///  A call that the firmware does not have gives an error in the list, <c>$88</c> in A, and carry set.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void UnknownCallsGiveAnError(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        foreach (byte call in (ReadOnlySpan<byte>)[0x00, 0x18, 0x1A, 0xFF])
        {
            Call(machine, call).Result.Should().Be(UnknownCall);
        }
    }

    /// <summary>
    ///  A socket opens once. The sockets that the firmware chooses go from <c>$80</c> up, and start after the first.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SocketsOpenAndClose(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).Should().BeEquivalentTo((Good, new byte[] { 0x81, 0, 0x20, 0, 0 }));
        Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).List[0].Should().Be(0x82);
        Call(machine, OpenSocket, 9, 0, 0x20, 0, 0).Result.Should().Be(Good);
        Call(machine, OpenSocket, 9, 0, 0x20, 0, 0).Result.Should().Be(InUse);
        Call(machine, OpenSocket, 0x80, 0, 0x20, 0, 0).Result.Should().Be(BadSocket);

        // The firmware's own.
        Call(machine, OpenSocket, 1, 0, 0x20, 0, 0).Result.Should().Be(InUse);
        Call(machine, OpenSocket, 2, 0, 0x20, 0, 0).Result.Should().Be(InUse);

        Call(machine, CloseSocket, 9).Result.Should().Be(Good);
        Call(machine, CloseSocket, 9).Result.Should().Be(NotOpen);
        Call(machine, OpenSocket, 9, 0, 0x20, 0, 0).Result.Should().Be(Good);
    }

    /// <summary>
    ///  A datagram goes out with the short header to this network, and with the long one and its checksum to another. The
    ///  most data is 586 bytes, as the guide has it, in ROM 03 only. In the others it is 581, or 573 with the long header.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void DatagramsGoOut(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).Result.Should().Be(Good);
        Poke(machine, Data, [1, 2, 3, 4]);
        Send(length: 4).Should().Be(Good);
        List<byte[]> frames = Frames(sent);
        frames.Should().HaveCount(2);
        frames[0].Should().Equal(Everyone, Node, Request);
        frames[1].Should().Equal(Everyone, Node, Datagram, 0, 9, 7, 0x81, 9, 1, 2, 3, 4);

        int most = version == Apple2gsRomVersion.Rom03 ? 586 : 581;
        Send(length: most).Should().Be(Good);
        Frames(sent)[1].Should().HaveCount(3 + 5 + most);
        Send(length: most + 1).Should().Be(TooLong);
        sent.Should().BeEmpty();

        // Network 5: the checksum adds each byte and turns the sum to the left.
        Send(length: 4, network: 5).Should().Be(Good);
        byte[] frame = Frames(sent)[1];
        ushort sum = 0;
        foreach (byte value in frame.AsSpan(7)) { sum = ushort.RotateLeft((ushort)(sum + value), 1); }
        frame.Should().Equal(
            [Everyone, Node, LongDatagram, 0, 17, (byte)(sum >> 8), (byte)sum, 0, 5, 0, 0, Everyone, Node, 7, 0x81, 9, 1, 2, 3, 4]);

        most = version == Apple2gsRomVersion.Rom03 ? 586 : 573;
        Send(length: most, network: 5).Should().Be(Good);
        Send(length: most + 1, network: 5).Should().Be(TooLong);

        // A node that is not there does not answer the question before the data.
        Send(length: 4, node: 10).Should().Be(NoAnswer);
        Frames(sent).Should().HaveCount(32).And.OnlyContain(ask => ask.SequenceEqual(new byte[] { 10, Node, Request }));

        ushort Send(int length, byte network = 0, byte node = Everyone)
        {
            sent.Clear();
            SetBuffer(machine, length);
            return Call(machine, SendDatagram, 1, 0, network, node, 7, 0x81, 9, Buffers & 0xFF, Buffers >> 8, 0, 0).Result;
        }
    }

    /// <summary>
    ///  A timer returns after its quarter-seconds, or runs a program's routine then, and one that has ended cannot be
    ///  removed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TimersEnd(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        byte[] timer = [0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0];
        double start = Seconds(machine);
        Call(machine, InstallTimer, timer).Result.Should().Be(Good);
        (Seconds(machine) - start).Should().BeInRange(0.7, 1.1);
        Call(machine, RemoveTimer, timer).Result.Should().Be(NoTimer);

        SetRoutine(machine);
        timer[0] = Routine & 0xFF;
        timer[1] = Routine >> 8;
        CallAlone(machine, List, InstallTimer, timer);
        machine.Bus.Peek(List + 2).Should().Be(0xFF);
        machine.Run(seconds: 1.2);
        machine.Bus.Peek(Count).Should().Be(1);
        machine.Bus.Peek(List + 2).Should().Be(0);

        CallAlone(machine, OtherList, InstallTimer, timer);
        Poke(machine, OtherList, [0, RemoveTimer]);
        Go(machine, OtherList).Should().Be(Good);
        machine.Run(seconds: 1.2);
        machine.Bus.Peek(Count).Should().Be(1);
    }

    /// <summary>
    ///  A name is registered when nobody answers for it, and only once, and small letters are the same as
    ///  capitals, but not in ROM 00. Its zone has to be "*". A lookup does not find the machine's own name.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void NamesAreRegistered(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).Result.Should().Be(Good);
        sent.Clear();
        Register("Tester", "Retrocore", "*").Should().Be(Good);
        List<byte[]> frames = Frames(sent);
        frames.Should().HaveCount(2 * 3);
        byte[] name = Text("Tester", "Retrocore", "*");
        byte[] lookup = frames[1];
        lookup[..10].Should().Equal(Everyone, Node, Datagram, 0, 31, 2, 2, 2, 0x21, lookup[9]);
        lookup[10..].Should().Equal([0, 0, Node, 2, 0, .. name]);

        // The program's memory for a name is in the list of names now.
        Register("Tester", "Retrocore", "*", at: 0x3080).Should().Be(NameExists);
        Register("TESTER", "RETROcore", "*", at: 0x3080)
            .Should().Be(version == Apple2gsRomVersion.Rom00 ? Good : NameExists);

        Register("Tester", "Retrocore", "Zone", at: 0x3180).Should().Be(BadName);

        Poke(machine, 0x3100, name);
        byte[] list = [0, 0, 0, 0, 0, 0x31, 0, 0, 1, 1, 0, 0, 0, 1, 0, 0x40, 0, 0, 5, 0xEE];
        (ushort result, list) = Call(machine, LookupName, list);
        result.Should().Be(Good);
        list[19].Should().Be(0);
        Call(machine, ConfirmName, 0, 0, 0, 0, 0, 0x31, 0, 0, 1, 1, 0, 0, 0, 0, 7, 0x81, 0).Result.Should().Be(NoName);

        Call(machine, RemoveName, 0, 0x31, 0, 0).Result.Should().Be(Good);
        Call(machine, RemoveName, 0, 0x31, 0, 0).Result.Should().Be(NoName);

        ushort Register(string value, string type, string zone, ushort at = Name)
        {
            Poke(machine, at, [.. new byte[9], .. Text(value, type, zone)]);
            return Call(machine, RegisterName, 0, 0, 0, 0, (byte)at, (byte)(at >> 8), 0, 0, 1, 2, 0, 0, 0x81, 0).Result;
        }
    }

    /// <summary>
    ///  Another node's lookup gets the names that match, where "=" matches any. The zone does not count. Until the
    ///  machine has sent a lookup itself, its replies have 0 as their sending socket and their kind.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void LookupsAreAnswered(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).Result.Should().Be(Good);
        byte[] name = Text("Tester", "Retrocore", "*");
        Poke(machine, Name, [.. new byte[9], .. name]);
        Call(machine, RegisterName, 0, 0, 0, 0, Name & 0xFF, Name >> 8, 0, 0, 1, 2, 0, 0, 0x81, 1).Result.Should().Be(Good);

        // The reply goes to the address in the lookup, for all here, and not to the sender.
        sent.Clear();
        Ask("retrocore").Should().Equal(
            [Everyone, Node, Datagram, 0, 31, 0x33, 0, 0, 0x31, 7, 0, 0, Node, 0x81, 1, .. name]);

        Poke(machine, 0x3100, Text("Else", "Retrocore", "*"));
        Call(machine, LookupName, 0, 0, 0, 0, 0, 0x31, 0, 0, 1, 1, 0, 0, 0, 1, 0, 0x40, 0, 0, 5, 0).Result.Should().Be(Good);
        Ask("=", "Elsewhere").Should().Equal(
            [Everyone, Node, Datagram, 0, 31, 0x33, 2, 2, 0x31, 7, 0, 0, Node, 0x81, 1, .. name]);

        Ask("Other").Should().BeNull();

        byte[]? Ask(string type, string zone = "*")
        {
            sent.Clear();
            byte[] lookup = [0x21, 7, 0, 0, Everyone, 0x33, 0, .. Text("=", type, zone)];
            Receive(machine, toSocket: 2, fromSocket: 2, kind: 2, lookup);
            machine.Run(seconds: 0.4);
            return Frames(sent) is [_, byte[] reply] ? reply : null;
        }
    }

    /// <summary>
    ///  A request without an answer is sent again as often as the list says, and then fails.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void RequestsAreSentAgain(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        SetResponse(machine, length: 2);
        sent.Clear();
        Call(machine, SendATPReq, RequestList(length: 2)).Result.Should().Be(NoResponse);
        List<byte[]> frames = Frames(sent);
        frames.Should().HaveCount(2 * 3);
        frames[1].Should().Equal(Everyone, Node, Datagram, 0, 15, 0x44, frames[1][6], 3, 0x40, 1, 0, 1, 0xB1, 0, 0, 0, 0xDE, 0xAD);
        frames[5].Should().Equal(frames[1]);
        Call(machine, CancelATPReq, 0, 1).Result.Should().Be(NoTransaction);
    }

    /// <summary>
    ///  A request that is to happen exactly once is kept for its response. ROM 03 keeps it for 30 seconds; ROM 01 does
    ///  not set the time, and forgets it at the next quarter-second, so that only a response before that goes out.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="wait">Whether the program waits before it responds.</param>
    /// <param name="expected">The response's result.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01, false, Busy)]
    [DataRow(Apple2gsRomVersion.Rom01, true, NoTransaction)]
    [DataRow(Apple2gsRomVersion.Rom03, false, Busy)]
    [DataRow(Apple2gsRomVersion.Rom03, true, Busy)]
    public void RequestsAreKept(Apple2gsRomVersion version, bool wait, int expected)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        byte socket = Listen(machine);
        byte[] request = [0x60, 1, 0x12, 0x34, 1, 2, 3, 4, 0xBE, 0xEF];

        // Right after a quarter-second, so that there is time before the next.
        Call(machine, InstallTimer, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0).Result.Should().Be(Good);
        Receive(machine, socket, fromSocket: 0x55, kind: 3, request);

        // Any call that holds the network's work gives the packet to its socket at its end.
        Call(machine, RemoveTimer, new byte[12]).Result.Should().Be(NoTimer);
        byte[] list = Bytes(machine, OtherList, 33);
        list[2].Should().Be(0);
        list[8..21].Should().Equal(socket, 0, 0, Everyone, 0x55, 0x12, 0x34, 16, 0, Received & 0xFF, Received >> 8, 0, 0);
        list[21..29].Should().Equal(1, 2, 3, 4, 2, 0, 0x60, 1);
        Bytes(machine, Received, 2).Should().Equal(0xBE, 0xEF);

        if (wait) { machine.Run(seconds: 0.6); }
        SetResponse(machine, length: 2);
        sent.Clear();
        CallAlone(machine, List, SendATPResp, ResponseList(socket, flags: 0x20));
        ushort result = ResultOf(machine, List);
        result.Should().Be((ushort)expected);
        List<byte[]> frames = Frames(sent);
        if (expected == NoTransaction)
        {
            frames.Should().BeEmpty();
            return;
        }

        frames.Should().HaveCount(2);
        frames[1].Should().Equal(
            Everyone, Node, Datagram, 0, 15, 0x55, socket, 3, 0xB0, 0, 0x12, 0x34, 0, 0, 0, 0, 0xDE, 0xAD);

        // The other end's release ends the call.
        Receive(machine, socket, fromSocket: 0x55, kind: 3, [0xC0, 0, 0x12, 0x34, 0, 0, 0, 0]);
        machine.Run(seconds: 0.4);
        Bytes(machine, List + 2, 2).Should().Equal(0, 0);
        Call(machine, RelATPCB, ResponseList(socket, flags: 0)[4..11]).Result.Should().Be(NoTransaction);
    }

    /// <summary>
    ///  The close of a socket ends the calls that wait for requests on it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ClosedSocketEndsItsCalls(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        byte socket = Listen(machine);
        Call(machine, CloseATPSocket, socket).Result.Should().Be(Good);
        ResultOf(machine, OtherList).Should().Be(SocketClosed);
    }

    /// <summary>
    ///  A response has at most 573 bytes in ROMs 00 and 01, and 578 in ROM 03, as in the protocol. For another network,
    ///  a byte after the list asks for the checksum.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ResponsesGoOut(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineOnNetwork(version, out List<byte> sent);
        (ushort result, byte[] opened) = Call(machine, OpenATPSocket, 0);
        result.Should().Be(Good);
        byte socket = opened[0];
        int most = version == Apple2gsRomVersion.Rom03 ? 578 : 573;
        sent.Clear();
        SetResponse(machine, most);
        Call(machine, SendATPResp, ResponseList(socket, flags: 0)).Result.Should().Be(Good);
        Frames(sent)[1].Should().HaveCount(3 + 5 + 8 + most);
        sent.Clear();
        SetResponse(machine, most + 1);
        Call(machine, SendATPResp, ResponseList(socket, flags: 0)).Result.Should().Be(TooLong);
        sent.Should().BeEmpty();

        SetResponse(machine, length: 2);
        byte[] list = ResponseList(socket, flags: 0);
        list[6] = 7;
        foreach (byte after in (ReadOnlySpan<byte>)[0, 1])
        {
            sent.Clear();
            list[0x1E - 4] = after;
            Call(machine, SendATPResp, list).Result.Should().Be(Good);
            byte[] frame = Frames(sent)[1];
            frame[2].Should().Be(LongDatagram);
            (frame[5] | frame[6]).Should().Match(sum => sum != 0 == (after != 0));
        }
    }

    /// <summary>
    ///  After a request with too much data, no timer ends in ROMs 00 and 01: the call leaves the network's work held. ROM
    ///  03 tries as often as the list says, and goes on.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void LongRequestsStopTheTimers(Apple2gsRomVersion version)
    {
        bool isLast = version == Apple2gsRomVersion.Rom03;
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        Call(machine, SendATPReq, RequestList(length: 600)).Result.Should().Be(isLast ? NoResponse : RequestTooLong);
        CallAlone(machine, OtherList, InstallTimer, [0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0]);
        machine.Run(seconds: 1.5);
        machine.Bus.Peek(OtherList + 2).Should().Be(isLast ? (byte)0 : (byte)0xFF);
    }

    /// <summary>
    ///  <c>GetGlobal</c> does not return in ROMs 00 and 01, which pull a byte too much off the stack. In ROM 03 it gives
    ///  an error without a packet.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void GetGlobalReturnsInTheLastRomOnly(Apple2gsRomVersion version)
    {
        bool isLast = version == Apple2gsRomVersion.Rom03;
        Apple2gsMachine machine = MachineOnNetwork(version, out _);
        Poke(machine, List, [0, GetGlobal, 0, 0, Received & 0xFF, Received >> 8, 0, 0, 0, 0]);
        TryRun(machine, CallProgram((ushort)List), instructions: 200_000).Should().Be(isLast);
        if (isLast) { ResultOf(machine, List).Should().Be(NoPacket); }
    }

    /// <summary>
    ///  ROM 03 has two more calls. <c>CancelTimer</c> stops a timer as <c>RemoveTimer</c> does, but gives its list an
    ///  error and runs its routine. <c>NBPKill</c> ends a lookup of names that is on its way.
    /// </summary>
    [TestMethod]
    public void LastRomCancelsCalls()
    {
        Apple2gsMachine machine = MachineOnNetwork(Apple2gsRomVersion.Rom03, out _);
        SetRoutine(machine);
        CallAlone(machine, OtherList, InstallTimer, [Routine & 0xFF, Routine >> 8, 0, 0, 0, 0, 200, 0, 0, 0, 0, 0]);
        Poke(machine, OtherList, [0, CancelTimer]);
        Go(machine, OtherList).Should().Be(TimerCancelled);
        machine.Bus.Peek(Count).Should().Be(1);

        Poke(machine, 0x3100, Text("Tester", "Retrocore", "*"));
        CallAlone(machine, OtherList, LookupName, [0, 0, 0, 0, 0, 0x31, 0, 0, 20, 20, 0, 0, 0, 1, 0, 0x40, 0, 0, 5, 0xEE]);
        ResultOf(machine, OtherList).Should().Be(0x04FF);
        byte[] kill = [OtherList & 0xFF, OtherList >> 8, 0, 0];
        Call(machine, NBPKill, kill).Result.Should().Be(Good);
        ResultOf(machine, OtherList).Should().Be(LookupCancelled);
        Call(machine, NBPKill, kill).Result.Should().Be(NoLookup);
    }

    /// <summary>
    ///  ROM 03 checks more of a call's list: a request with more than $0578 bytes, a datagram without a kind, a name with
    ///  an empty string, and a kind of packet that a program cannot have. After the last the network's work stays held,
    ///  so no timer ends.
    /// </summary>
    [TestMethod]
    public void LastRomChecksItsLists()
    {
        Apple2gsMachine machine = MachineOnNetwork(Apple2gsRomVersion.Rom03, out _);
        Call(machine, SendATPReq, RequestList(length: 0x0578)).Result.Should().Be(NoResponse);
        Call(machine, SendATPReq, RequestList(length: 0x0579)).Result.Should().Be(RequestTooLong);

        byte socket = Call(machine, OpenSocket, 0, 0, 0x20, 0, 0).List[0];
        SetBuffer(machine, length: 2);
        byte[] datagram = [0, 0, 0, Everyone, 0x44, socket, 0, Buffers & 0xFF, Buffers >> 8, 0, 0];
        Call(machine, SendDatagram, datagram).Result.Should().Be(BadSocket);
        datagram[6] = 5;
        Call(machine, SendDatagram, datagram).Result.Should().Be(Good);

        Poke(machine, Name, [.. new byte[9], .. Text("", "Retrocore", "*")]);
        Call(machine, RegisterName, 0, 0, 0, 0, Name & 0xFF, Name >> 8, 0, 0, 1, 2, 0, 0, socket, 0).Result.Should().Be(BadName);

        Call(machine, LAPWrite, Everyone, 0, Buffers & 0xFF, Buffers >> 8, 0, 0).Result.Should().Be(BadKind);
        CallAlone(machine, OtherList, InstallTimer, [0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0]);
        machine.Run(seconds: 1.5);
        machine.Bus.Peek(OtherList + 2).Should().Be(0xFF);
    }

    // Opens a socket for requests, and waits for one with the list at OtherList.
    private static byte Listen(Apple2gsMachine machine)
    {
        (ushort result, byte[] opened) = Call(machine, OpenATPSocket, 0);
        result.Should().Be(Good);
        byte[] list = new byte[29];
        list[4] = opened[0];
        list[11] = 16;
        list[13] = Received & 0xFF;
        list[14] = Received >> 8;
        CallAlone(machine, OtherList, GetATPReq, list);
        ResultOf(machine, OtherList).Should().Be(Busy);
        return opened[0];
    }

    // The list of a request to node $FF, socket $44, from its fifth byte on: for one response, tried again twice, after a
    // quarter-second each.
    private static byte[] RequestList(int length)
    {
        byte[] list = new byte[37];
        list[7] = Everyone;
        list[8] = 0x44;
        BinaryPrimitives.WriteUInt16LittleEndian(list.AsSpan(11), (ushort)length);
        BinaryPrimitives.WriteUInt16LittleEndian(list.AsSpan(13), Data);
        list[17] = 0xB1;
        list[21] = 1;
        BinaryPrimitives.WriteUInt16LittleEndian(list.AsSpan(22), ResponseBuffer);
        list[27] = 1;
        list[28] = 2;
        list[29] = 1;
        return list;
    }

    // The list of a response to node $FF, socket $55, transaction $1234, from its fifth byte on: one buffer, the only
    // one of the message. The four bytes after the 24 of the list are 0.
    private static byte[] ResponseList(byte socket, byte flags) =>
    [
        0, 0, 0, 0, socket, 0, 0, Everyone, 0x55, 0x12, 0x34, 1, 1, ResponseBuffer & 0xFF, ResponseBuffer >> 8, 0, 0,
        flags, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ];

    // The buffer of a response: the length, the address, four bytes for the program and the count that came.
    private static void SetResponse(Apple2gsMachine machine, int length)
    {
        Poke(machine, ResponseBuffer, [(byte)length, (byte)(length >> 8), Data & 0xFF, Data >> 8, 0, 0, 0, 0, 0, 0, 0, 0]);
        Poke(machine, Data, [0xDE, 0xAD]);
    }

    // The list of a datagram's buffers: six bytes for the header, one buffer, and the end.
    private static void SetBuffer(Apple2gsMachine machine, int length) =>
        Poke(machine, Buffers, [0, 0, 0, 0, 0, 0, (byte)length, (byte)(length >> 8), Data & 0xFF, Data >> 8, 0, 0, 0xFF, 0xFF]);

    // A routine that counts how often it runs, and ends as GetInfo says.
    private static void SetRoutine(Apple2gsMachine machine)
    {
        byte[] end = Call(machine, GetInfo, new byte[12]).List;
        Poke(machine, Count, [0]);
        Poke(machine, Routine, [0xEE, Count & 0xFF, Count >> 8, 0x4C, end[0], end[1]]);
    }

    private static byte[] Text(params ReadOnlySpan<string> parts)
    {
        List<byte> text = [];
        foreach (string part in parts)
        {
            text.Add((byte)part.Length);
            text.AddRange(Encoding.ASCII.GetBytes(part));
        }

        return [.. text];
    }

    // Puts a datagram from all, for this node, in the firmware's queue, as the interrupt of the serial chip does: the
    // address of the next packet, the length, a sum that the short header leaves unused, and the link's header first.
    private static void Receive(Apple2gsMachine machine, byte toSocket, byte fromSocket, byte kind, ReadOnlySpan<byte> data)
    {
        const int FirstPacket = 0x10A9;
        const int Room = 0x100;

        Span<byte> bank = machine.Bus.MegaII.Ram.Slice(Apple2gsBus.BankSize, Apple2gsBus.BankSize);
        int first = BinaryPrimitives.ReadUInt16LittleEndian(bank[FirstPacket..]);
        int length = 5 + data.Length;
        byte[] packet =
        [
            0, 0, (byte)length, 0, 0, 0, Node, Everyone, Datagram, 0, (byte)length, toSocket, fromSocket, kind, .. data
        ];

        BinaryPrimitives.WriteUInt16LittleEndian(packet, (ushort)(first + Room));
        packet.CopyTo(bank[first..]);
        bank.Slice(first + Room, 2).Clear();
    }

    // The packets that went out: three bytes for the link's own, and else the length after them.
    private static List<byte[]> Frames(List<byte> sent)
    {
        List<byte[]> frames = [];
        int start = 0;
        while (start < sent.Count)
        {
            int length = sent[start + 2] >= 0x80 ? 3 : 3 + ((sent[start + 3] & 3) << 8 | sent[start + 4]);
            frames.Add([.. sent.GetRange(start, length)]);
            start += length;
        }

        return frames;
    }

    // The settings in the battery RAM. The number of the setting of the node is its place there.
    private const int NodeSetting = 0x80;

    private static Span<byte> SettingsOf(Apple2gsMachine machine) => machine.Bus.MegaII.Vgc.RealTimeClock.Ram;

    private static double Seconds(Apple2gsMachine machine) =>
        (double)machine.Bus.Clock.Now * Apple2gsClock.Rate.Denominator / Apple2gsClock.Rate.Numerator;

    // Starts a machine with AppleTalk on its modem port, and its protocols as node 5: ROMs 00 and 01 have it in slot 7,
    // and ROM 03 as a setting of slot 2. The firmware reads that as the power comes on.
    private static Apple2gsMachine MachineOnNetwork(Apple2gsRomVersion version, out List<byte> sent)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        Span<byte> settings = SettingsOf(machine);
        if (version == Apple2gsRomVersion.Rom03)
        {
            settings[0x22] = 2;
            Apple2gsBatteryRam.WriteChecksum(settings);
        }
        else
        {
            Apple2gsBatteryRam.SetSlot(settings, slot: 7, card: false);
        }

        byte[] kept = settings.ToArray();
        machine = Apple2gsRoms.LoadMachineOrSkip(version);
        kept.CopyTo(SettingsOf(machine));
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");

        // Whole packets, without their checksums.
        List<byte> bytes = sent = [];
        List<byte> packet = [];
        machine.Bus.MegaII.Scc.SdlcTransmitted = (channelB, unit, value) =>
        {
            channelB.Should().BeTrue();
            if (unit == SdlcUnit.Data) { packet.Add(value); }
            else if (packet.Count > 0)
            {
                bytes.AddRange(packet[..^2]);
                packet.Clear();
            }
        };

        (ushort result, byte[] list) = Call(machine, Init, 0x80, 0, 0, 0, 0, Node, 0, 0, 0, 0);
        result.Should().Be(Good);
        list[5].Should().Be(Node);
        return machine;
    }

    // Makes a call and waits for its end. The list is from its fifth byte on, after the call's number and the result.
    private static (ushort Result, byte[] List) Call(Apple2gsMachine machine, byte call, params ReadOnlySpan<byte> list)
    {
        Poke(machine, List, [0, call, 0, 0, .. list]);
        return (Go(machine, (ushort)List), Bytes(machine, List + 4, list.Length));
    }

    // Starts a call that goes on alone.
    private static void CallAlone(Apple2gsMachine machine, uint address, byte call, ReadOnlySpan<byte> list)
    {
        Poke(machine, address, [0x80, call, 0, 0, .. list]);
        Go(machine, (ushort)address);
    }

    // Goes to the firmware's jump in bank $E1, and returns the list's result.
    private static ushort Go(Apple2gsMachine machine, ushort list)
    {
        Run(machine, CallProgram(list));
        ushort result = ResultOf(machine, list);
        bool isError = result != 0 && (result & 0xFF) != 0xFF;
        Bytes(machine, Outcome, 3).Should().Equal(isError ? [0x88, 0x88, 1] : [0, 0, 0]);
        return result;
    }

    // A program that makes a call in native mode with the list's address, and keeps A and the carry.
    private static byte[] CallProgram(ushort list) =>
    [
        0x18, 0xFB, 0xC2, 0x30, 0xA2, (byte)list, (byte)(list >> 8), 0xA0, 0, 0, 0x22, 0x14, 0x10, 0xE1,
        0x8D, Outcome & 0xFF, Outcome >> 8, 0xE2, 0x30, 0xA9, 0, 0x2A, 0x8D, (Outcome + 2) & 0xFF, Outcome >> 8,
        0x38, 0xFB
    ];

    private static ushort ResultOf(Apple2gsMachine machine, uint list) =>
        BinaryPrimitives.ReadUInt16LittleEndian(Bytes(machine, list + 2, 2));

    private static byte[] Bytes(Apple2gsMachine machine, uint address, int count)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = machine.Bus.Peek(address + (uint)i); }
        return bytes;
    }
}
