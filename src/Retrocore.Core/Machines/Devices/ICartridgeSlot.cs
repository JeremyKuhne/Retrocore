// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A device that holds a ROM-only cartridge, independently of writable media.
/// </summary>
/// <remarks>
///  <para>
///   The device's <see cref="IDevice.Id"/> names the physical slot, not its cartridge or image, and remains stable
///   across mounts. <see cref="MountGeneration"/> changes for a successful insert or eject, not for a failed one or
///   an empty eject. The combination identifies a mount even when a slot is built again.
///  </para>
///  <para>
///   A mounted ROM is write-protected and never changed by the machine as media. It has no save format, journal or
///   mutable-medium assumption; the machine can still own volatile board state. The slot never resets the machine:
///   after a change it reports whether a reset is required, and the caller acknowledges one that actually occurred.
///  </para>
/// </remarks>
public interface ICartridgeSlot : IDevice
{
    /// <summary>
    ///  Gets what the slot supports now. <see cref="CartridgeSlotCapabilities.ResetRequired"/> can depend on whether
    ///  the slot is selected; <see cref="ResetRequired"/> says whether a completed change is still awaiting that reset.
    /// </summary>
    CartridgeSlotCapabilities Capabilities { get; }

    /// <summary>
    ///  Gets the process-wide generation for the current mount, or for the empty slot when it is empty.
    /// </summary>
    int MountGeneration { get; }

    /// <summary>
    ///  Gets whether a successful runtime change still requires a machine reset. A failed change leaves it alone.
    /// </summary>
    bool ResetRequired { get; }

    /// <summary>
    ///  Gets the mounted cartridge's board or hardware type, or null when empty or unknown.
    /// </summary>
    string? Board { get; }

    /// <summary>
    ///  Gets the mounted cartridge's source, or null when empty or unknown.
    /// </summary>
    string? Source { get; }

    /// <summary>
    ///  Gets the mounted cartridge's source hash, or null when empty or unknown.
    /// </summary>
    string? SourceHash { get; }

    /// <summary>
    ///  Ejects the cartridge without saving or retaining it.
    /// </summary>
    /// <returns>True when a cartridge left, false when the slot was already empty.</returns>
    /// <exception cref="NotSupportedException">The slot does not support runtime eject.</exception>
    bool Eject();

    /// <summary>
    ///  Acknowledges a machine reset that satisfied a pending requirement; it does not reset the machine or change
    ///  the mount generation.
    /// </summary>
    void AcknowledgeReset();

    /// <summary>
    ///  Acknowledges a reset requested for a particular mount, without clearing a newer mount's requirement.
    /// </summary>
    /// <param name="mountGeneration">The generation the reset was requested for.</param>
    /// <exception cref="InvalidOperationException">Another mount is now in the slot.</exception>
    void AcknowledgeReset(int mountGeneration)
    {
        if (mountGeneration != MountGeneration)
        {
            throw new InvalidOperationException($"Another mount is in {Info.Name} since the reset was requested.");
        }

        AcknowledgeReset();
    }
}
