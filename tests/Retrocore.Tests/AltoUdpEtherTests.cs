// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoUdpEther"/>: the datagrams' format, and packets between stations on this computer.
/// </summary>
[TestClass]
public class AltoUdpEtherTests
{
    /// <summary>
    ///  A datagram is the length in words and the words, high byte first, as ContrAlto 2 writes and reads them.
    /// </summary>
    [TestMethod]
    public void DatagramsAreContraltos()
    {
        byte[] datagram = AltoUdpEther.Encode([0x2211, 0x0200, 0xABCD]);
        datagram.Should().Equal(0, 3, 0x22, 0x11, 0x02, 0x00, 0xAB, 0xCD);
        AltoUdpEther.Decode(datagram).Should().Equal(0x2211, 0x0200, 0xABCD);
    }

    /// <summary>
    ///  A datagram that isn't a packet gives none.
    /// </summary>
    [TestMethod]
    public void OtherDatagramsAreIgnored()
    {
        AltoUdpEther.Decode([]).Should().BeNull();
        AltoUdpEther.Decode([0, 0]).Should().BeNull();
        AltoUdpEther.Decode([0, 1, 0x22]).Should().BeNull();
        AltoUdpEther.Decode([0, 2, 0x22, 0x11]).Should().BeNull();
        AltoUdpEther.Decode([0, 1, 0x22, 0x11, 0]).Should().BeNull();
    }

    /// <summary>
    ///  On this computer's cable, every other station hears a packet, and the one that sends it doesn't.
    /// </summary>
    [TestMethod]
    public void StationsOnThisComputerHearEachOther()
    {
        using AltoUdpEther first = new(network: false);
        using AltoUdpEther second = new(network: false);
        using AltoUdpEther third = new(network: false);

        // Other runs of the tests can be on the cable too.
        ushort mark = (ushort)Random.Shared.Next(0x10000);
        first.Send([0x0001, 0x1357, mark]);
        Hears(second, mark, TimeSpan.FromSeconds(10)).Should().BeTrue();
        Hears(third, mark, TimeSpan.FromSeconds(10)).Should().BeTrue();
        Hears(first, mark, TimeSpan.FromMilliseconds(200)).Should().BeFalse();
    }

    /// <summary>
    ///  A datagram comes from the port that it goes to, as the IFS server needs.
    /// </summary>
    [TestMethod]
    public void SendsFromThePortItListensOn()
    {
        using UdpClient listener = new(AddressFamily.InterNetwork);
        listener.Client.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, optionValue: true);
        listener.Client.Bind(new IPEndPoint(AltoUdpEther.ComputerAddress, AltoUdpEther.ComputerPort));
        listener.JoinMulticastGroup(IPAddress.Parse("239.255.42.24"), IPAddress.Loopback);
        listener.Client.ReceiveTimeout = 10_000;
        using AltoUdpEther ether = new(network: false);
        ushort[] packet = [0x0001, 0x1357, (ushort)Random.Shared.Next(0x10000)];
        ether.Send(packet);

        // Other runs of the tests can be on the cable too.
        IPEndPoint from = new(IPAddress.Any, 0);
        byte[] datagram;
        do
        {
            datagram = listener.Receive(ref from);
        }
        while (!datagram.AsSpan().SequenceEqual(AltoUdpEther.Encode(packet)));

        from.Port.Should().Be(AltoUdpEther.ComputerPort);
    }

    /// <summary>
    ///  A packet broadcast on two networks is taken once, and again when its sender repeats it.
    /// </summary>
    [TestMethod]
    public void AnotherNetworksCopyIsDropped()
    {
        using AltoUdpEther ether = new(network: false);
        IPEndPoint wired = new(IPAddress.Parse("192.0.2.1"), 5000);
        IPEndPoint wireless = new(IPAddress.Parse("198.51.100.1"), 5000);
        ether.IsCopy(wired, [0, 1, 0x22, 0x11]).Should().BeFalse();
        ether.IsCopy(wireless, [0, 1, 0x22, 0x11]).Should().BeTrue();
        ether.IsCopy(wired, [0, 1, 0x22, 0x11]).Should().BeFalse();
        ether.IsCopy(wireless, [0, 1, 0x22, 0x11]).Should().BeTrue();
        ether.IsCopy(wired, [0, 2, 0x22, 0x11, 1, 2]).Should().BeFalse();

        // Another station between a packet and its copy, from the same port, is another sender.
        ether.IsCopy(wired, [0, 1, 0x22, 0x12]).Should().BeFalse();
        ether.IsCopy(wireless, [0, 2, 0x22, 0x11, 1, 2]).Should().BeTrue();
    }

    private static bool Hears(AltoUdpEther ether, ushort mark, TimeSpan wait)
    {
        Stopwatch time = Stopwatch.StartNew();
        while (time.Elapsed < wait)
        {
            if (ether.Receive() is not { } packet)
            {
                Thread.Sleep(1);
            }
            else if (packet is [_, 0x1357, _] && packet[2] == mark)
            {
                return true;
            }
        }

        return false;
    }
}
