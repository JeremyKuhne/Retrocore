// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Z80 family's interrupt daisy chain: the protocol its peripherals share. It finds the device that may
///  interrupt, passes the Z80's acknowledge to it, and watches the opcode fetches for <c>RETI</c> to end its service.
/// </summary>
/// <remarks>
///  <para>
///   A board builds one with its devices in priority order and, each T-state, calls <see cref="Request"/> before the
///   Z80 runs and <see cref="Observe"/> (or <see cref="ObserveFetch"/> when <c>FetchedOpcode</c> holds) after. What
///   stays with the board: the order, NMI, and any wait states.
///  </para>
///  <para>
///   <c>RETI</c> is <c>ED 4D</c>. As the chips' manuals describe, the devices pair a fetch of <c>ED</c> with the next
///   opcode fetch, an NMI's ignored fetch among them; what the chips do with an <c>ED</c> and <c>4D</c> that are not
///   one <c>RETI</c> is unverified (see docs/Trs80Model3And2.md).
///  </para>
/// </remarks>
public sealed class Z80DaisyChain
{
    private readonly IZ80DaisyDevice[] _devices;
    private IZ80DaisyDevice[] _activeDevices;
    private IZ80DaisyDevice? _requester;
    private bool _afterEd;

    /// <summary>
    ///  Creates the chain.
    /// </summary>
    /// <param name="devices">The devices, highest priority first.</param>
    public Z80DaisyChain(params IZ80DaisyDevice[] devices)
    {
        _devices = [.. devices];
        _activeDevices = FilterActive(_devices);
    }

    /// <summary>
    ///  Finds the device the Z80 would serve now: the first on the chain that requests, unless one before it is being
    ///  serviced. Call it before each T-state; an acknowledge in that T-state goes to this device.
    /// </summary>
    /// <returns>The device's vector for the Z80's interrupt data, or null when none may interrupt.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public byte? Request() => Find(out _requester);

    /// <summary>
    ///  Gets the vector <see cref="Request"/> would return now, without changing which device an acknowledge goes to.
    /// </summary>
    public byte? PendingVector
    {
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        get => Find(out _);
    }

    // The first device on the chain that requests, unless one before it is being serviced.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private byte? Find(out IZ80DaisyDevice? requester)
    {
        IZ80DaisyDevice[] devices = _activeDevices;
        for (int index = 0; index < devices.Length; index++)
        {
            IZ80DaisyDevice device = devices[index];
            int state = device.PollInterrupt();
            if (state >= 0)
            {
                requester = device;
                return (byte)state;
            }

            if (state < -1)
            {
                break;
            }
        }

        requester = null;
        return null;
    }

    /// <summary>
    ///  Watches the T-state the Z80 just ran: an interrupt acknowledge goes to the device <see cref="Request"/> found,
    ///  and the opcode fetches of <c>ED</c> then <c>4D</c> end the service of the first device being serviced.
    /// </summary>
    /// <param name="cycle">The T-state.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Observe(ProcessorCycle cycle)
    {
        if (cycle.Operation == BusOperation.InterruptAcknowledge)
        {
            ObserveFetch(interruptAcknowledge: true, opcode: 0);
        }
        else if (cycle.IsOpcodeFetch && cycle.Operation == BusOperation.Read)
        {
            ObserveFetch(interruptAcknowledge: false, cycle.Value);
        }
    }

    /// <summary>
    ///  Watches an M1 opcode fetch or interrupt acknowledge T-state without constructing a
    ///  <see cref="ProcessorCycle"/>.
    /// </summary>
    /// <param name="interruptAcknowledge">Whether the T-state acknowledged a maskable interrupt.</param>
    /// <param name="opcode">
    ///  The fetched opcode value when <paramref name="interruptAcknowledge"/> is <see langword="false"/>.
    /// </param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void ObserveFetch(bool interruptAcknowledge, ushort opcode)
    {
        if (interruptAcknowledge)
        {
            _requester?.Acknowledge();
        }
        else
        {
            if (_afterEd && opcode == 0x4D)
            {
                ReturnFromInterrupt();
            }

            _afterEd = opcode == 0xED;
        }
    }

    /// <summary>
    ///  Forgets a fetched <c>ED</c>, as a reset of the Z80 does; the devices reset themselves.
    /// </summary>
    public void Reset() => _afterEd = false;

    /// <summary>
    ///  Puts a device in a place on the chain, for a test to probe a machine's wiring.
    /// </summary>
    /// <param name="index">The place, 0 for the highest priority.</param>
    /// <param name="device">The device.</param>
    internal void Replace(int index, IZ80DaisyDevice device)
    {
        _devices[index] = device;
        _activeDevices = FilterActive(_devices);
    }

    private static IZ80DaisyDevice[] FilterActive(IZ80DaisyDevice[] devices)
    {
        int count = 0;
        for (int index = 0; index < devices.Length; index++)
        {
            if (devices[index].CanInterrupt) { count++; }
        }

        if (count == devices.Length) { return devices; }
        IZ80DaisyDevice[] active = new IZ80DaisyDevice[count];
        int write = 0;
        for (int index = 0; index < devices.Length; index++)
        {
            if (devices[index].CanInterrupt) { active[write++] = devices[index]; }
        }

        return active;
    }

    private void ReturnFromInterrupt()
    {
        foreach (IZ80DaisyDevice device in _activeDevices)
        {
            if (device.InService)
            {
                device.ReturnFromInterrupt();
                return;
            }
        }
    }
}
