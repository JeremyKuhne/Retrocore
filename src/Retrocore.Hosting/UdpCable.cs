// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  A network cable between programs over UDP: it listens at a port, and keeps the packets that come until the machine
///  takes them.
/// </summary>
/// <typeparam name="TPacket">A packet, as the machine takes it.</typeparam>
internal abstract class UdpCable<TPacket> : DisposableBase
    where TPacket : class
{
    // The most packets kept for a machine that isn't taking them, such as one the debugger has stopped.
    private const int MostWaiting = 64;

    private const int RetryMilliseconds = 100;

    private readonly ConcurrentQueue<TPacket> _waiting = [];
    private readonly CancellationTokenSource _closing = new();

    /// <summary>
    ///  Opens the port, which other cables on this computer can have open too.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="network">
    ///  <see langword="true"/> to hear the local network, <see langword="false"/> for this computer alone.
    /// </param>
    /// <exception cref="SocketException">The port can't be opened.</exception>
    protected UdpCable(int port, bool network)
    {
        Socket = new(AddressFamily.InterNetwork, SocketType.Dgram, ProtocolType.Udp);
        try
        {
            Socket.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, optionValue: true);
            Socket.Bind(new IPEndPoint(network ? IPAddress.Any : ComputerAddress, port));
        }
        catch
        {
            Socket.Dispose();
            throw;
        }
    }

    /// <summary>
    ///  Gets the address that a cable on this computer alone listens at.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Windows Firewall asks about a program that listens at every address, whatever it hears there, but not
    ///   about one that listens at the loopback address. Only Windows gives a socket at that address a multicast
    ///   group's datagrams, so elsewhere it is every address, and joining the group on the loopback interface keeps
    ///   the network out.
    ///  </para>
    /// </remarks>
    internal static IPAddress ComputerAddress { get; } =
        OperatingSystem.IsWindows() ? IPAddress.Loopback : IPAddress.Any;

    /// <summary>
    ///  Gets the cable's socket.
    /// </summary>
    protected Socket Socket { get; }

    /// <summary>
    ///  Takes the next packet another machine has sent.
    /// </summary>
    /// <returns>The packet, or <see langword="null"/> when there is none.</returns>
    public TPacket? Receive() => _waiting.TryDequeue(out TPacket? packet) ? packet : null;

    /// <summary>
    ///  Gets a datagram's packet.
    /// </summary>
    /// <param name="from">Where the datagram is from.</param>
    /// <param name="datagram">The datagram.</param>
    /// <returns>
    ///  The packet, or <see langword="null"/> for one that isn't for the machine: this cable's own, come back, another
    ///  network's copy of the last one, or not a packet.
    /// </returns>
    protected abstract TPacket? Take(IPEndPoint from, ReadOnlySpan<byte> datagram);

    /// <summary>
    ///  Starts to listen, once the constructor is ready for <see cref="Take"/>.
    /// </summary>
    protected void Listen() => _ = ListenAsync();

    /// <summary>
    ///  Has the cable use a multicast group on the loopback interface, which nothing outside the computer hears.
    /// </summary>
    /// <param name="group">The group.</param>
    protected void JoinOnThisComputer(IPAddress group)
    {
        MulticastOption membership = new(group, IPAddress.Loopback);
        Socket.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.AddMembership, membership);
        SendThrough(IPAddress.Loopback);
        Socket.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastTimeToLive, 0);
        Socket.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastLoopback, optionValue: true);
    }

    /// <summary>
    ///  Has multicast datagrams go out through a network.
    /// </summary>
    /// <param name="address">The computer's address on the network.</param>
    protected void SendThrough(IPAddress address) =>
        Socket.SetSocketOption(SocketOptionLevel.IP, SocketOptionName.MulticastInterface, address.GetAddressBytes());

    /// <summary>
    ///  Sends a datagram, or loses it if it can't be sent, as a packet on a real cable can be.
    /// </summary>
    /// <param name="datagram">The datagram.</param>
    /// <param name="destination">Where to.</param>
    protected void SendTo(ReadOnlySpan<byte> datagram, IPEndPoint destination)
    {
        try
        {
            Socket.SendTo(datagram, destination);
        }
        catch (Exception e) when (e is SocketException or ObjectDisposedException)
        {
        }
    }

    /// <summary>
    ///  Lists the computer's addresses on the networks it is on, without the loopback interface.
    /// </summary>
    /// <returns>The IPv4 addresses.</returns>
    /// <exception cref="NetworkInformationException">The networks can't be listed.</exception>
    protected static IEnumerable<UnicastIPAddressInformation> Networks() =>
        NetworkInterface.GetAllNetworkInterfaces()
            .Where(adapter => adapter.OperationalStatus == OperationalStatus.Up
                && adapter.NetworkInterfaceType != NetworkInterfaceType.Loopback)
            .SelectMany(adapter => adapter.GetIPProperties().UnicastAddresses)
            .Where(address => address.Address.AddressFamily == AddressFamily.InterNetwork);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _closing.Cancel();
            Socket.Dispose();
            _closing.Dispose();
        }
    }

    private async Task ListenAsync()
    {
        CancellationToken closing = _closing.Token;
        byte[] datagram = new byte[ushort.MaxValue];
        IPEndPoint any = new(IPAddress.Any, 0);
        while (!closing.IsCancellationRequested)
        {
            try
            {
                ValueTask<SocketReceiveFromResult> next = Socket.ReceiveFromAsync(datagram, any, closing);
                SocketReceiveFromResult result = await next.ConfigureAwait(continueOnCapturedContext: false);
                if (result.RemoteEndPoint is IPEndPoint from
                    && Take(from, datagram.AsSpan(0, result.ReceivedBytes)) is { } packet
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
            await Task.Delay(RetryMilliseconds, CancellationToken.None)
                .ConfigureAwait(continueOnCapturedContext: false);
        }
    }
}
