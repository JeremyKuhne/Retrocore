// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Tests;

// AppleTalk's driver .MPP, as Inside Macintosh, volume II, chapter 10 has its calls.
internal sealed partial class MacManagerCalls
{
    private const int LinkDriver = -10;

    // Low memory: the number that the computer had last, and the driver's variables, which start with its number.
    private const int LastNode = 0x1FA;
    private const uint DriverVariables = 0x2D8;

    private const int WriteLink = 243;
    private const int LookUpName = 251;
    private const int RegisterName = 253;

    /// <summary>
    ///  Opens the driver, which finds a node's number for the computer.
    /// </summary>
    /// <param name="last">The number the computer had last, which it tries first.</param>
    /// <returns>The number it has.</returns>
    public byte OpenAppleTalk(byte last)
    {
        machine.Bus.Ram[LastNode] = last;
        Open(".MPP").Should().Be((0, LinkDriver));
        return machine.Bus.Ram[(int)_calls.LongAt(DriverVariables)];
    }

    /// <summary>
    ///  Closes the driver.
    /// </summary>
    public void CloseAppleTalk() => Drive("Close", LinkDriver).Should().Be(0);

    /// <summary>
    ///  Sends a packet of the link's.
    /// </summary>
    /// <param name="node">The node it goes to.</param>
    /// <param name="type">Its type.</param>
    /// <param name="data">The data, which starts with its length in two bytes.</param>
    /// <returns>The error, or 0.</returns>
    public int SendPacket(byte node, byte type, ReadOnlySpan<byte> data)
    {
        uint packet = _calls.Bytes([node, 0, type, .. data]);
        uint parts = _calls.Words(data.Length + 3, Hi(packet), Lo(packet), 0);
        return Control(LinkDriver, WriteLink, 0, Hi(parts), Lo(parts));
    }

    /// <summary>
    ///  Gives the computer a name in the network, after asking whether another has it.
    /// </summary>
    /// <param name="name">The name, whose type is <c>Test</c>.</param>
    /// <param name="socket">The socket the name is for.</param>
    /// <returns>The error, or 0.</returns>
    public int Register(string name, byte socket)
    {
        // The next in the queue, the network and the node, which the driver fills in, the socket and an unused byte.
        uint element = _calls.Bytes([0, 0, 0, 0, 0, 0, 0, socket, 0, .. Entity(name)]);
        return Control(LinkDriver, RegisterName, 0x0803, Hi(element), Lo(element), 0x0100);
    }

    /// <summary>
    ///  Looks for names of the type <c>Test</c> in the network.
    /// </summary>
    /// <param name="name">The name, or <c>=</c> for all.</param>
    /// <returns>The nodes and the sockets that have such a name.</returns>
    public (byte Node, byte Socket)[] LookUp(string name)
    {
        const int Size = 256;
        uint entity = _calls.Bytes(Entity(name));
        uint found = _calls.Bytes(new byte[Size]);
        uint request = _calls.Bytes(new byte[80]);
        _calls.SetLong(request + 22, unchecked((uint)LinkDriver) & 0xFFFF);
        _calls.SetLong(request + 26, LookUpName << 16 | 0x0803);
        _calls.SetLong(request + 30, entity);
        _calls.SetLong(request + 34, found);
        _calls.SetLong(request + 38, Size << 16 | 8);
        ((short)_calls.Registers(Trap("Control"), request).D0).Should().Be(0);
        (byte Node, byte Socket)[] nodes = new (byte, byte)[_calls.At(request + 42)];
        ReadOnlySpan<byte> bytes = machine.Bus.Ram.Slice((int)found, Size);
        for (int index = 0; index < nodes.Length; index++)
        {
            nodes[index] = (bytes[2], bytes[3]);
            bytes = bytes[5..];
            for (int part = 0; part < 3; part++) { bytes = bytes[(1 + bytes[0])..]; }
        }

        return nodes;
    }

    // A name, its type and its zone, this one.
    private static byte[] Entity(string name) =>
        [(byte)name.Length, .. Encoding.ASCII.GetBytes(name), 4, .. "Test"u8, 1, (byte)'*'];
}
