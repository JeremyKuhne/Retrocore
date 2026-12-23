// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Collections.Concurrent;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using Retrocore.Machines.Alto;
using Touki;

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
///   Several machines on one computer listen on the same port, so each sends from a port of its own, by which it knows
///   its own datagrams when they come back.
///  </para>
///  <para>
///   A computer on several networks broadcasts a packet on each, so a station that hears more than one of them gets
///   copies, each from the sender's address on its network. The first is taken, and one that comes before the sender's
///   next packet is dropped. A later one is taken as a packet sent twice, which the Alto's protocols allow for.
///  </para>
/// </remarks>
internal sealed class AltoUdpEther : DisposableBase, IAltoEther
{
    /// <summary>
    ///  The local network's UDP port.
    /// </summary>
    internal const int NetworkPort = 42424;

    /// <summary>
    ///  This computer's UDP port, another so that ContrAlto can have <see cref="NetworkPort"/> to itself.
    /// </summary>
    internal const int ComputerPort = 42425;

    // The most packets kept for a machine that isn't taking them, such as one the debugger has stopped.
    private const int MostWaiting = 64;

    private const int RetryMilliseconds = 100;

    // The most senders remembered, which only something other than Altos would reach.
    private const int MostSenders = 256;

    private static readonly IPAddress s_computerGroup = IPAddress.Parse("239.255.42.24");

    private readonly Socket _receiver;
    private readonly Socket _sender;
    private readonly IPEndPoint[] _destinations;
    private readonly HashSet<IPAddress> _ownAddresses = [];
    private readonly int _ownPort;

    // Each sending port's last datagram taken, and the address it came from.
    private readonly Dictionary<int, (IPAddress Address, byte[] Datagram)> _lastTaken = [];
    private readonly ConcurrentQueue<ushort[]> _waiting = [];
    private readonly CancellationTokenSource _closing = new();

    /// <summary>
    ///  Connects to a cable.
    /// </summary>
    /// <param name="network">
    ///  <see langword="true"/> for the local network's cable, <see langword="false"/> for this computer's.
    /// </param>
    /// <exception cref="SocketException">The port can't be opened.</exception>
    /// <exception cref="NetworkInformationException">The computer's networks can't be listed.</exception>
    internal AltoUdpEther(bool network)
    {
        int port = network ? NetworkPort : ComputerPort;
        _receiver = new(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        _sender = new(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        try
        {
            _receiver.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, optionValue: true);
            _receiver.Bind(new IPEndPoint(IPAddress.Any, port));
            _ownAddresses.Add(IPAddress.Loopback);
            if (network)
            {
                _sender.EnableBroadcast = true;
                _sender.Bind(new IPEndPoint(IPAddress.Any, 0));
                HashSet<IPAddress> broadcasts = Broadcasts(_ownAddresses);
                _destinations = [.. broadcasts.Select(address => new IPEndPoint(address, port))];
            }
            else
            {
                MulticastOption group = new(s_computerGroup, IPAddress.Loopback);
                _receiver.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.AddMembership, group);
                byte[] loopback = IPAddress.Loopback.GetAddressBytes();
                _sender.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastInterface, loopback);
                _sender.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastTimeToLive, 0);
                _sender.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastLoopback, optionValue: true);
                _sender.Bind(new IPEndPoint(IPAddress.Loopback, 0));
                _destinations = [new(s_computerGroup, port)];
            }

            _ownPort = ((IPEndPoint?)_sender.LocalEndPoint)?.Port ?? 0;
        }
        catch
        {
            _receiver.Dispose();
            _sender.Dispose();
            throw;
        }

        _ = ListenAsync();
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
        foreach (IPEndPoint destination in _destinations)
        {
            try
            {
                _sender.SendTo(datagram, destination);
            }
            catch (Exception e) when (e is SocketException or ObjectDisposedException)
            {
            }
        }
    }

    /// <inheritdoc/>
    public ushort[]? Receive() => _waiting.TryDequeue(out ushort[]? packet) ? packet : null;

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _closing.Cancel();
            _receiver.Dispose();
            _sender.Dispose();
            _closing.Dispose();
        }
    }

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
    /// <param name="datagram">The datagram.</param>
    /// <returns><see langword="true"/> if it is a copy.</returns>
    /// <remarks>
    ///  <para>
    ///   A sender that repeats a packet sends it from the same address again, so its first copy is taken.
    ///  </para>
    /// </remarks>
    internal bool IsCopy(IPEndPoint from, ReadOnlySpan<byte> datagram)
    {
        if (_lastTaken.TryGetValue(from.Port, out (IPAddress Address, byte[] Datagram) last)
            && !last.Address.Equals(from.Address)
            && datagram.SequenceEqual(last.Datagram))
        {
            return true;
        }

        if (_lastTaken.Count >= MostSenders)
        {
            _lastTaken.Clear();
        }

        _lastTaken[from.Port] = (from.Address, datagram.ToArray());
        return false;
    }

    // The broadcast address of each network the computer is on, whose own addresses go in the set.
    private static HashSet<IPAddress> Broadcasts(HashSet<IPAddress> own)
    {
        HashSet<IPAddress> broadcasts = [];
        foreach (NetworkInterface adapter in NetworkInterface.GetAllNetworkInterfaces())
        {
            if (adapter.OperationalStatus != OperationalStatus.Up
                || adapter.NetworkInterfaceType == NetworkInterfaceType.Loopback)
            {
                continue;
            }

            foreach (UnicastIPAddressInformation address in adapter.GetIPProperties().UnicastAddresses)
            {
                if (address.Address.AddressFamily == AddressFamily.InterNetwork)
                {
                    own.Add(address.Address);
                    uint mask = BinaryPrimitives.ReadUInt32BigEndian(address.IPv4Mask.GetAddressBytes());
                    uint host = BinaryPrimitives.ReadUInt32BigEndian(address.Address.GetAddressBytes());
                    byte[] broadcast = new byte[4];
                    BinaryPrimitives.WriteUInt32BigEndian(broadcast, host | ~mask);
                    broadcasts.Add(new IPAddress(broadcast));
                }
            }
        }

        return broadcasts;
    }

    // Whether a datagram is this cable's own, come back.
    private bool IsOwn(IPEndPoint from) => from.Port == _ownPort && _ownAddresses.Contains(from.Address);

    private async Task ListenAsync()
    {
        CancellationToken closing = _closing.Token;
        byte[] datagram = new byte[ushort.MaxValue];
        IPEndPoint any = new(IPAddress.Any, 0);
        while (!closing.IsCancellationRequested)
        {
            try
            {
                ValueTask<SocketReceiveFromResult> next = _receiver.ReceiveFromAsync(datagram, any, closing);
                SocketReceiveFromResult result = await next.ConfigureAwait(continueOnCapturedContext: false);
                if (result.RemoteEndPoint is IPEndPoint from
                    && !IsOwn(from)
                    && Decode(datagram.AsSpan(0, result.ReceivedBytes)) is { } packet
                    && !IsCopy(from, datagram.AsSpan(0, result.ReceivedBytes))
                    && _waiting.Count < MostWaiting)
                {
                    _waiting.Enqueue(packet);
                }

                continue;
            }
            catch (SocketException)
            {
                // That datagram is lost; the next can still come.
            }
            catch (Exception e) when (e is OperationCanceledException or ObjectDisposedException)
            {
                return;
            }

            // After a failure, wait, in case it lasts.
            await Task.Delay(RetryMilliseconds, CancellationToken.None).ConfigureAwait(continueOnCapturedContext: false);
        }
    }
}
