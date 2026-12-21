// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Z80 family peripheral on the interrupt daisy chain: it requests interrupts in mode 2, supplies its vector when
///  the Z80 acknowledges one, and holds off the devices after it in the chain until the routine returns with
///  <c>RETI</c>.
/// </summary>
public interface IZ80DaisyDevice
{
    /// <summary>
    ///  Gets whether the device can ever request an interrupt or enter service on the daisy chain. Devices that never
    ///  interrupt return <see langword="false"/> so <see cref="Z80DaisyChain"/> can omit them from per-T-state polling.
    /// </summary>
    bool CanInterrupt => true;

    /// <summary>
    ///  Gets the vector of the device's highest-priority interrupt that no interrupt of its own being serviced
    ///  outranks, or null when it requests none.
    /// </summary>
    byte? PendingVector { get; }

    /// <summary>
    ///  Gets whether one of the device's interrupts is being serviced, which holds off later devices.
    /// </summary>
    bool InService { get; }

    /// <summary>
    ///  Polls the device's daisy-chain state in one call: <c>0..255</c> when requesting an interrupt with that vector,
    ///  <c>-2</c> when an interrupt is in service (holding off lower-priority devices), or <c>-1</c> when idle.
    /// </summary>
    /// <returns>The pending vector (<c>0..255</c>), <c>-2</c> if in service, or <c>-1</c> if idle.</returns>
    int PollInterrupt() => PendingVector is { } vector ? vector : InService ? -2 : -1;

    /// <summary>
    ///  Acknowledges the interrupt <see cref="PendingVector"/> names: it is serviced until <c>RETI</c>.
    /// </summary>
    void Acknowledge();

    /// <summary>
    ///  Ends the service of the device's highest-priority interrupt being serviced, as <c>RETI</c> does.
    /// </summary>
    void ReturnFromInterrupt();
}
