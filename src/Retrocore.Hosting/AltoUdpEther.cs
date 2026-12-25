// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using Retrocore.Machines.Alto;

namespace Retrocore.Hosting;

/// <summary>
///  An Alto's Ethernet cable over UDP: each packet goes to every other Alto on the cable.
/// </summary>
/// <remarks>
///  <para>
///   A cable is one of two kinds. On the local network, datagrams are broadcast to port 42424 on every network the
///   computer is on, so the Altos of other computers hear them, ContrAlto's included. On this computer alone, they go to
///   a multicast group over the loopback interface, which nothing outside the computer hears. The two are separate:
///   Altos on one computer hear each other when they are on the same kind, and by broadcast only while the computer is
///   on a network.
///  </para>
///  <para>
///   A datagram is the packet's length in words, without a checksum, and its words, all high byte first. That format and
///   the port are ContrAlto 2's (<c>UDPEncapsulation.cs</c>, BSD-3-Clause, Josh Dersch and Living Computers: Museum+Labs;
///   THIRD-PARTY-NOTICES entry 29), which no document describes.
///  </para>
///  <para>
///   A datagram is sent from the port that it goes to, as ContrAlto 2's are: LCM+L's IFS server, run beside this, takes
///   no others. So several machines on one computer have the same address and port, and each knows its own datagrams,
///   when they come back, by what is in them: a packet has its sender's host address, which no other Alto on the cable
///   may have.
///  </para>
///  <para>
///   A computer on several networks broadcasts a packet on each, so a station that hears more than one of them gets
///   copies, each from the sender's address on its network. The first is taken, and one that comes before the sender's
///   next packet is dropped. A later one is taken as a packet sent twice, which the Alto's protocols allow for.
///  </para>
/// </remarks>
internal sealed class AltoUdpEther : UdpCable<ushort[]>, IAltoEther
{
    /// <summary>
    ///  The local network's UDP port.
    /// </summary>
    internal const int NetworkPort = 42424;

    /// <summary>
    ///  This computer's UDP port, another so that ContrAlto can have <see cref="NetworkPort"/> to itself.
    /// </summary>
    internal const int ComputerPort = 42425;

    // The most senders remembered, which only something other than Altos would reach.
    private const int MostSenders = 256;

    private static readonly IPAddress s_computerGroup = IPAddress.Parse("239.255.42.24");

    // How many of the last datagrams sent are kept, to know them when they come back.
    private const int MostSent = 256;

    private readonly IPEndPoint[] _destinations;

    // The last datagrams sent, which the machine adds to and the listener looks in.
    private readonly Queue<byte[]> _sent = [];
    private readonly Lock _sentLock = new();

    // Each sender's last datagram taken, by its port and host address, and the address it came from.
    private readonly Dictionary<(int Port, byte Host), (IPAddress Address, byte[] Datagram)> _lastTaken = [];

    /// <summary>
    ///  Connects to a cable.
    /// </summary>
    /// <param name="network">
    ///  <see langword="true"/> for the local network's cable, <see langword="false"/> for this computer's.
    /// </param>
    /// <exception cref="SocketException">The port can't be opened.</exception>
    /// <exception cref="NetworkInformationException">The computer's networks can't be listed.</exception>
    internal AltoUdpEther(bool network)
        : base(network ? NetworkPort : ComputerPort, network)
    {
        try
        {
            if (network)
            {
                Socket.EnableBroadcast = true;
                _destinations = [.. Broadcasts().Select(address => new IPEndPoint(address, NetworkPort))];
            }
            else
            {
                JoinOnThisComputer(s_computerGroup);
                _destinations = [new(s_computerGroup, ComputerPort)];
            }
        }
        catch
        {
            Dispose();
            throw;
        }

        Listen();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A datagram that can't be sent is lost, as a packet on the Ethernet can be.
    ///  </para>
    /// </remarks>
    public void Send(ReadOnlySpan<ushort> packet)
    {
        byte[] datagram = Encode(packet);
        lock (_sentLock)
        {
            if (_sent.Count == MostSent)
            {
                _sent.Dequeue();
            }

            _sent.Enqueue(datagram);
        }

        foreach (IPEndPoint destination in _destinations)
        {
            SendTo(datagram, destination);
        }
    }

    /// <inheritdoc/>
    protected override ushort[]? Take(IPEndPoint from, ReadOnlySpan<byte> datagram) =>
        !IsOwn(datagram) && Decode(datagram) is { } packet && !IsCopy(from, datagram) ? packet : null;

    /// <summary>
    ///  Makes a packet's datagram.
    /// </summary>
    /// <param name="packet">The packet's words.</param>
    /// <returns>The datagram.</returns>
    internal static byte[] Encode(ReadOnlySpan<ushort> packet)
    {
        byte[] datagram = new byte[2 + (packet.Length * 2)];
        BinaryPrimitives.WriteUInt16BigEndian(datagram, (ushort)packet.Length);
        for (int i = 0; i < packet.Length; i++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(datagram.AsSpan(2 + (i * 2)), packet[i]);
        }

        return datagram;
    }

    /// <summary>
    ///  Gets a datagram's packet.
    /// </summary>
    /// <param name="datagram">The datagram.</param>
    /// <returns>
    ///  The packet's words, or <see langword="null"/> if it has none or its length isn't the datagram's.
    /// </returns>
    internal static ushort[]? Decode(ReadOnlySpan<byte> datagram)
    {
        if (datagram.Length < 4 || datagram.Length != 2 + (BinaryPrimitives.ReadUInt16BigEndian(datagram) * 2))
        {
            return null;
        }

        ushort[] packet = new ushort[(datagram.Length / 2) - 1];
        for (int i = 0; i < packet.Length; i++)
        {
            packet[i] = BinaryPrimitives.ReadUInt16BigEndian(datagram[(2 + (i * 2))..]);
        }

        return packet;
    }

    /// <summary>
    ///  Notes a datagram, and gets whether it is another network's copy of its sender's last one.
    /// </summary>
    /// <param name="from">Where it is from.</param>
    /// <param name="datagram">The datagram, which has a packet.</param>
    /// <returns><see langword="true"/> if it is a copy.</returns>
    /// <remarks>
    ///  <para>
    ///   A sender that repeats a packet sends it from the same address again, so its first copy is taken.
    ///  </para>
    /// </remarks>
    internal bool IsCopy(IPEndPoint from, ReadOnlySpan<byte> datagram)
    {
        // The packet's first word is its destination and its source.
        (int Port, byte Host) sender = (from.Port, datagram[3]);
        if (_lastTaken.TryGetValue(sender, out (IPAddress Address, byte[] Datagram) last)
            && !last.Address.Equals(from.Address)
            && datagram.SequenceEqual(last.Datagram))
        {
            return true;
        }

        if (_lastTaken.Count >= MostSenders)
        {
            _lastTaken.Clear();
        }

        _lastTaken[sender] = (from.Address, datagram.ToArray());
        return false;
    }

    // The broadcast address of each network the computer is on.
    private static HashSet<IPAddress> Broadcasts()
    {
        HashSet<IPAddress> broadcasts = [];
        foreach (UnicastIPAddressInformation address in Networks())
        {
            uint mask = BinaryPrimitives.ReadUInt32BigEndian(address.IPv4Mask.GetAddressBytes());
            uint host = BinaryPrimitives.ReadUInt32BigEndian(address.Address.GetAddressBytes());
            byte[] broadcast = new byte[4];
            BinaryPrimitives.WriteUInt32BigEndian(broadcast, host | ~mask);
            broadcasts.Add(new IPAddress(broadcast));
        }

        return broadcasts;
    }

    // Whether a datagram is this cable's own, come back.
    private bool IsOwn(ReadOnlySpan<byte> datagram)
    {
        lock (_sentLock)
        {
            foreach (byte[] sent in _sent)
            {
                if (datagram.SequenceEqual(sent))
                {
                    return true;
                }
            }
        }

        return false;
    }
}
