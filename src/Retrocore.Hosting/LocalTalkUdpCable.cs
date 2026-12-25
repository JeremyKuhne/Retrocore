// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  A LocalTalk cable over UDP: each frame goes to every other computer on the cable.
/// </summary>
/// <remarks>
///  <para>
///   A cable is one of two kinds. On the local network it is LocalTalk over UDP (LToUDP), which other emulators and
///   bridges to real LocalTalk networks have too: datagrams go to the multicast group 239.192.76.84 (the last two are
///   <c>LT</c>), port 1954, and are not passed on by routers. On this computer alone, they go to the same group at
///   another port over the loopback interface, which nothing outside the computer hears. The two are separate. The
///   documentation of multitalk's <c>ltou</c> package describes the format
///   (<see href="https://pkg.go.dev/github.com/sfiera/multitalk/pkg/ltou"/>).
///  </para>
///  <para>
///   A datagram is a number that the sender has chosen for itself, four bytes, and the frame without its checksum. The
///   sender knows its own by the number when they come back. Requests and clearances to send don't go over the cable:
///   each computer's <see cref="LocalTalkBox"/> has that dialog with it.
///  </para>
///  <para>
///   A computer on several networks sends a frame on each. A copy that comes over a second one before the sender's next
///   frame is dropped.
///  </para>
/// </remarks>
internal sealed class LocalTalkUdpCable : UdpCable<byte[]>, ILocalTalkCable
{
    /// <summary>
    ///  The local network's UDP port.
    /// </summary>
    internal const int NetworkPort = 1954;

    /// <summary>
    ///  This computer's UDP port.
    /// </summary>
    internal const int ComputerPort = 1955;

    private const int SenderSize = 4;

    // The node, the sender's and the type.
    private const int HeaderSize = 3;

    // The most senders remembered, which only something other than LocalTalk would reach.
    private const int MostSenders = 256;

    private static readonly IPAddress s_group = IPAddress.Parse("239.192.76.84");

    private readonly uint _sender = (uint)Random.Shared.NextInt64(1L << 32);
    private readonly IPEndPoint _destination;

    // The computer's address on each network that frames go out through, or none for the interface that is set already.
    private readonly IPAddress[] _networks = [];

    // Each sender's last datagram taken, and the address it came from.
    private readonly Dictionary<uint, (IPAddress Address, byte[] Datagram)> _lastTaken = [];

    /// <summary>
    ///  Connects to a cable.
    /// </summary>
    /// <param name="network">
    ///  <see langword="true"/> for the local network's cable, <see langword="false"/> for this computer's.
    /// </param>
    /// <exception cref="SocketException">The port can't be opened.</exception>
    /// <exception cref="NetworkInformationException">The computer's networks can't be listed.</exception>
    internal LocalTalkUdpCable(bool network)
        : base(network ? NetworkPort : ComputerPort, network)
    {
        _destination = new(s_group, network ? NetworkPort : ComputerPort);
        try
        {
            if (network) { _networks = [.. Networks().Select(address => address.Address).Where(Join)]; }

            // A computer that is on no network has at least its own programs.
            if (_networks.Length == 0) { JoinOnThisComputer(s_group); }
        }
        catch
        {
            Dispose();
            throw;
        }

        Listen();
    }

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> frame)
    {
        byte[] datagram = new byte[SenderSize + frame.Length];
        BinaryPrimitives.WriteUInt32BigEndian(datagram, _sender);
        frame.CopyTo(datagram.AsSpan(SenderSize));
        if (_networks.Length <= 1)
        {
            SendTo(datagram, _destination);
            return;
        }

        foreach (IPAddress network in _networks)
        {
            try
            {
                SendThrough(network);
            }
            catch (Exception e) when (e is SocketException or ObjectDisposedException)
            {
                // The computer has left that network, or the cable is closed.
                continue;
            }

            SendTo(datagram, _destination);
        }
    }

    /// <inheritdoc/>
    protected override byte[]? Take(IPEndPoint from, ReadOnlySpan<byte> datagram) => Decode(from, datagram);

    /// <summary>
    ///  Gets a datagram's frame.
    /// </summary>
    /// <param name="from">Where the datagram is from.</param>
    /// <param name="datagram">The datagram.</param>
    /// <returns>
    ///  The frame, or <see langword="null"/> for this cable's own, another network's copy, or one that is too short.
    /// </returns>
    internal byte[]? Decode(IPEndPoint from, ReadOnlySpan<byte> datagram)
    {
        if (datagram.Length < SenderSize + HeaderSize) { return null; }
        uint sender = BinaryPrimitives.ReadUInt32BigEndian(datagram);
        if (sender == _sender) { return null; }
        if (_lastTaken.TryGetValue(sender, out (IPAddress Address, byte[] Datagram) last)
            && !last.Address.Equals(from.Address)
            && datagram.SequenceEqual(last.Datagram))
        {
            return null;
        }

        if (_lastTaken.Count >= MostSenders) { _lastTaken.Clear(); }
        _lastTaken[sender] = (from.Address, datagram.ToArray());
        return datagram[SenderSize..].ToArray();
    }

    // Takes part in the group on a network, if that has multicast, and leaves frames going out through it.
    private bool Join(IPAddress network)
    {
        try
        {
            Socket.SetSocketOption(
                SocketOptionLevel.IP,
                SocketOptionName.AddMembership,
                new MulticastOption(s_group, network));

            SendThrough(network);
            return true;
        }
        catch (SocketException)
        {
            return false;
        }
    }
}
