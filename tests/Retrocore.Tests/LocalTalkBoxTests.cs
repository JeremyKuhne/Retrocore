// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The LocalTalk box: the dialogs that it has with its computer for the cable's frames and for the computer's.
/// </summary>
[TestClass]
public class LocalTalkBoxTests
{
    private const ulong Second = 7_833_600;
    private const ulong Clock = 3_672_000;
    private const byte Node = 0x21;
    private const byte Other = 0x42;

    private readonly Scc8530 _scc = new(Second, Clock, Clock, Clock);
    private readonly MacTestLocalTalk _cable;
    private readonly LocalTalkBox _box;

    // The frame that comes at the port, and those that have come, as text.
    private readonly List<byte> _frame = [];
    private readonly List<string> _frames = [];

    /// <summary>
    ///  Sets the controller as the Macintosh's driver does, with a box on channel B.
    /// </summary>
    public LocalTalkBoxTests()
    {
        _cable = new([]);
        _box = new(_scc, channelB: true, Second, _cable);
        _scc.SdlcTransmitted = (_, unit, value) => _box.Send(unit, value);
        ReadOnlySpan<(byte Register, byte Value)> settings =
        [
            (4, 0x20), (10, 0xE0), (6, Node), (7, 0x7E), (12, 6), (13, 0), (14, 0xC0), (3, 0xDD), (11, 0x70),
            (14, 0x21), (5, 0x60)
        ];

        foreach ((byte register, byte value) in settings) { Set(register, value); }
    }

    /// <summary>
    ///  A request for a node is cleared at the port and doesn't reach the cable, and the packet after it does.
    /// </summary>
    [TestMethod]
    public void ClearsRequests()
    {
        Send(Other, Node, 0x84);
        Run(microseconds: 1000);
        _frames.Should().Equal("214285");
        _cable.Sent.Should().BeEmpty();
        Send(Other, Node, 1, 0, 3, 9);
        _cable.Sent.Should().ContainSingle().Which.Should().Equal(Other, Node, 1, 0, 3, 9);

        Send(0xFF, Node, 0x84);
        Run(microseconds: 1000);
        _frames.Should().HaveCount(1, "one for all gets no clearance");
        Send(Node, Node, 0x81);
        _cable.Sent[^1].Should().Equal(Node, Node, 0x81);
    }

    /// <summary>
    ///  Nothing goes on the cable while the port's line driver is off, nor a frame with a wrong checksum.
    /// </summary>
    [TestMethod]
    public void SendsOnlyWhatIsOnTheLine()
    {
        Send([Other, Node, 0x81], sender: 0x69);
        _cable.Sent.Should().BeEmpty();

        // The checksum starts with zeros.
        Set(10, 0x60);
        Send(Other, Node, 0x81);
        _cable.Sent.Should().BeEmpty();
    }

    /// <summary>
    ///  A packet for the node comes after a request and the computer's clearance.
    /// </summary>
    [TestMethod]
    public void AsksForAClearance()
    {
        _cable.Deliver(Node, Other, 1, 0, 3, 9);
        RunUntilFrame();
        _frames.Should().Equal("214284");
        Read(10).Should().Be(0xC0, "the pulse before it has the line used");
        Send(Other, Node, 0x85);
        RunUntilFrame();
        _frames.Should().Equal("214284", "214201000309");
        Run(microseconds: 100_000);
        _frames.Should().HaveCount(2);
        _cable.Sent.Should().BeEmpty("a clearance stays here");
    }

    /// <summary>
    ///  Without a clearance the request comes 32 times, with 400 microseconds or more between them, and then the
    ///  cable's next frame has its turn.
    /// </summary>
    [TestMethod]
    public void GivesUpAfter32Requests()
    {
        _cable.Deliver(Node, Other, 1, 0, 3, 9);
        _cable.Deliver(Node, Other, 0x82);
        ulong last = 0;
        for (int i = 0; i < 32; i++)
        {
            RunUntilFrame();
            _frames[^1].Should().Be("214284");
            if (i != 0) { (_scc.Now - last).Should().BeGreaterThan(400 * Second / 1_000_000); }
            last = _scc.Now;
        }

        RunUntilFrame();
        _frames[^1].Should().Be("214282");
    }

    /// <summary>
    ///  A packet for all follows its request, and what is for other nodes, or is a request, doesn't come at all.
    /// </summary>
    [TestMethod]
    public void OthersFramesStayAway()
    {
        _cable.Deliver(0x30, Other, 1, 0, 2);
        _cable.Deliver(Node, Other, 0x84);
        _cable.Deliver(Node, Other);
        _cable.Deliver(0xFF, Other, 1, 0, 2);
        Run(microseconds: 5000);
        _frames.Should().Equal("FF4284", "FF42010002");
    }

    /// <summary>
    ///  A request that meets the computer's own frame comes again after it.
    /// </summary>
    [TestMethod]
    public void WaitsForTheComputer()
    {
        _cable.Deliver(Node, Other, 1, 0, 3, 9);
        while ((_scc.ReadControl(channelB: true) & Scc8530.Hunting) != 0) { Step(); }
        Send(0xFF, Node, 1, 0, 2);
        _cable.Sent.Should().ContainSingle();
        _frames.Should().BeEmpty();
        RunUntilFrame();
        _frames.Should().Equal("214284");
    }

    /// <summary>
    ///  A frame for all, or one of the link's own, that meets the computer's frame isn't lost either, and what the
    ///  computer sends after one's end doesn't bring it again.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="expected">What comes for it.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xFF, Other, 1, 0, 2 }, "FF4284 FF42010002")]
    [DataRow(new byte[] { Node, Other, 0x82 }, "214282")]
    public void SendsWhatWasCutOffAgain(byte[] frame, string expected)
    {
        _cable.Deliver(frame);
        while ((_scc.ReadControl(channelB: true) & Scc8530.Hunting) != 0) { Step(); }
        Send(0xFF, Node, 1, 0, 2);
        _frames.Should().BeEmpty();
        Run(microseconds: 5000);
        string.Join(' ', _frames).Should().Be(expected);
        Send(0xFF, Node, 1, 0, 2);
        Run(microseconds: 5000);
        string.Join(' ', _frames).Should().Be(expected);
    }

    /// <summary>
    ///  A frame whose closing flag is still to come when the computer begins to send comes again.
    /// </summary>
    [TestMethod]
    public void AFrameWithoutItsEndComesAgain()
    {
        // The second byte of its checksum is on the line when all but one of the five are in the receiver.
        _cable.Deliver(Node, Other, 0x82);
        _scc.WriteControl(channelB: true, 0x30);
        int bytes = 0;
        while (bytes < 4)
        {
            _scc.RunTo(_scc.Now + 40);
            _box.RunTo(_scc.Now);
            while ((_scc.ReadControl(channelB: true) & Scc8530.ReceiveCharacterAvailable) != 0)
            {
                _ = _scc.ReadData(channelB: true);
                bytes++;
            }
        }

        // That is when the fifth byte has come; the flag is still to come.
        Send(0xFF, Node, 1, 0, 2);
        _frames.Should().BeEmpty();
        RunUntilFrame();
        _frames.Should().Equal("214282");
    }

    /// <summary>
    ///  The cable's next frame starts 400 microseconds or more after the computer has left the line.
    /// </summary>
    [TestMethod]
    public void LeavesAGap()
    {
        Send(0xFF, Node, 1, 0, 2);
        ulong end = _scc.Now;
        _cable.Deliver(Node, Other, 0x82);
        while (Read(10) == 0) { Step(); }
        (_scc.Now - end).Should().BeGreaterThan(400 * Second / 1_000_000);
    }

    private void Step()
    {
        ulong now = _scc.Now + 40;
        _scc.RunTo(now);
        _box.RunTo(now);
        while ((_scc.ReadControl(channelB: true) & Scc8530.ReceiveCharacterAvailable) != 0)
        {
            byte status = Read(1);
            _frame.Add(_scc.ReadData(channelB: true));
            if ((status & Scc8530.EndOfFrame) == 0) { continue; }
            (status & Scc8530.ChecksumError).Should().Be(0);
            _frames.Add(Convert.ToHexString([.. _frame[..^2]]));
            _frame.Clear();
            _scc.WriteControl(channelB: true, 0x30);
        }
    }

    private void Run(ulong microseconds)
    {
        ulong end = _scc.Now + microseconds * Second / 1_000_000;
        while (_scc.Now < end) { Step(); }
    }

    private void RunUntilFrame()
    {
        int count = _frames.Count;
        ulong end = _scc.Now + Second;
        while (_frames.Count == count)
        {
            _scc.Now.Should().BeLessThan(end);
            Step();
        }
    }

    private void Send(params byte[] frame) => Send(frame, sender: 0x6B);

    // Sends a frame as the Macintosh's driver does, with the receiver off.
    private void Send(byte[] frame, byte sender)
    {
        Set(5, sender);
        Set(3, 0xD0);
        Run(microseconds: 80);
        _scc.WriteControl(channelB: true, 0x80);
        for (int i = 0; i < frame.Length; i++)
        {
            while ((_scc.ReadControl(channelB: true) & Scc8530.TransmitBufferEmpty) == 0) { Step(); }
            _scc.WriteData(channelB: true, frame[i]);
            if (i == 0) { _scc.WriteControl(channelB: true, 0xC0); }
        }

        while ((_scc.ReadControl(channelB: true) & Scc8530.TransmitUnderrun) == 0) { Step(); }
        while ((_scc.ReadControl(channelB: true) & Scc8530.TransmitBufferEmpty) == 0) { Step(); }
        Set(5, 0x62);
        Run(microseconds: 80);
        Set(5, 0x60);
        Set(3, 0xDD);
    }

    private void Set(byte register, byte value)
    {
        _scc.WriteControl(channelB: true, register);
        _scc.WriteControl(channelB: true, value);
    }

    private byte Read(byte register)
    {
        _scc.WriteControl(channelB: true, register);
        return _scc.ReadControl(channelB: true);
    }
}
