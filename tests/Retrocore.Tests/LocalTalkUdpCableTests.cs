// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="LocalTalkUdpCable"/>: the datagrams' format, and frames between computers on this one's cable.
/// </summary>
[TestClass]
public class LocalTalkUdpCableTests
{
    /// <summary>
    ///  Every other computer on the cable gets a frame, and the one that sends it doesn't.
    /// </summary>
    [TestMethod]
    public void OthersGetAFrame()
    {
        using LocalTalkUdpCable first = new(network: false);
        using LocalTalkUdpCable second = new(network: false);
        using LocalTalkUdpCable third = new(network: false);
        byte[] frame = Frame();
        first.Send(frame);
        Gets(second, frame, TimeSpan.FromSeconds(10)).Should().BeTrue();
        Gets(third, frame, TimeSpan.FromSeconds(10)).Should().BeTrue();
        Gets(first, frame, TimeSpan.FromMilliseconds(200)).Should().BeFalse();
    }

    /// <summary>
    ///  A datagram is the sender's number, which stays the same, and the frame.
    /// </summary>
    [TestMethod]
    public void DatagramsStartWithTheSender()
    {
        using UdpClient listener = new(AddressFamily.InterNetwork);
        listener.Client.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, optionValue: true);
        listener.Client.Bind(new IPEndPoint(LocalTalkUdpCable.ComputerAddress, LocalTalkUdpCable.ComputerPort));
        listener.JoinMulticastGroup(IPAddress.Parse("239.192.76.84"), IPAddress.Loopback);
        listener.Client.ReceiveTimeout = 10_000;
        using LocalTalkUdpCable cable = new(network: false);
        using LocalTalkUdpCable other = new(network: false);
        byte[] first = Heard(cable);
        byte[] second = Heard(cable);
        first[..4].Should().Equal(second[..4]);
        Heard(other)[..4].Should().NotEqual(first[..4]);

        byte[] Heard(LocalTalkUdpCable from)
        {
            // Other runs of the tests can be on the cable too.
            byte[] frame = Frame();
            from.Send(frame);
            IPEndPoint sender = new(IPAddress.Any, 0);
            byte[] datagram;
            do
            {
                datagram = listener.Receive(ref sender);
            }
            while (datagram.Length != frame.Length + 4 || !datagram.AsSpan(4).SequenceEqual(frame));

            return datagram;
        }
    }

    /// <summary>
    ///  A frame that comes over two networks is taken once, and again when its sender repeats it.
    /// </summary>
    [TestMethod]
    public void AnotherNetworksCopyIsDropped()
    {
        // A closed one doesn't listen, so that nothing else comes between these.
        LocalTalkUdpCable cable = new(network: false);
        cable.Dispose();
        IPEndPoint wired = new(IPAddress.Parse("192.0.2.1"), 5000);
        IPEndPoint wireless = new(IPAddress.Parse("198.51.100.1"), 5000);
        cable.Decode(wired, [1, 2, 3, 4, 0x21, 0x42, 0x82]).Should().Equal(0x21, 0x42, 0x82);
        cable.Decode(wireless, [1, 2, 3, 4, 0x21, 0x42, 0x82]).Should().BeNull();
        cable.Decode(wired, [1, 2, 3, 4, 0x21, 0x42, 0x82]).Should().NotBeNull();
        cable.Decode(wireless, [1, 2, 3, 5, 0x21, 0x42, 0x82]).Should().NotBeNull("another computer sent it");
        cable.Decode(wired, [1, 2, 3, 4, 0x21, 0x42]).Should().BeNull();
    }

    private static byte[] Frame() => [0x21, 0x42, 0x82, .. BitConverter.GetBytes(Random.Shared.NextInt64())];

    private static bool Gets(LocalTalkUdpCable cable, byte[] frame, TimeSpan wait)
    {
        Stopwatch time = Stopwatch.StartNew();
        while (time.Elapsed < wait)
        {
            if (cable.Receive() is not { } received) { Thread.Sleep(1); }
            else if (received.AsSpan().SequenceEqual(frame)) { return true; }
        }

        return false;
    }
}
