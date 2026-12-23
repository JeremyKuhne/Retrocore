// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's devices and installed hardware as the debugger and hosts use them: its drives and their media, the
///  Retro Devices view's rows and their actions, the cards in its slots, and the machine's own requests.
/// </summary>
internal interface IDeviceService
{
    /// <summary>
    ///  Gets the machine's installed devices, such as its floppy and tape drives.
    /// </summary>
    IReadOnlyList<IDevice> Installed { get; }

    /// <summary>
    ///  Gets the machine's installed hardware, in the order the Retro Devices view lists it: built-in parts, then
    ///  each slot or option, empty ones included, with the devices on each.
    /// </summary>
    /// <returns>The rows.</returns>
    IReadOnlyList<HardwareRow> Hardware();

    /// <summary>
    ///  Carries out a <c>retro/device</c> action on one of <see cref="Installed"/>.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <param name="action"><c>insert</c>, <c>eject</c>, <c>record</c>, <c>writeProtect</c> or <c>save</c>.</param>
    /// <param name="args">
    ///  The request: <c>path</c> for insert and record, and for save when not the media's own image;
    ///  <c>writeProtected</c> for writeProtect.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  The device does not support the action, or an argument is missing.
    /// </exception>
    void DeviceAction(IDevice device, string action, JsonObject args);

    /// <summary>
    ///  Changes a row of the installed hardware, such as putting a card in a free slot or taking one out.
    /// </summary>
    /// <param name="id">The row, such as <c>slot5</c>.</param>
    /// <param name="action">What to do: an action the row lists.</param>
    /// <param name="args">The request's arguments, such as the card to add.</param>
    /// <exception cref="ArgumentException">The row does not take the action, or an argument is wrong.</exception>
    void HardwareAction(string id, string action, JsonObject args);

    /// <summary>
    ///  Gets the cards in the machine's slots, for a later launch to restore, such as <c>{ "4": "mockingboard" }</c>.
    /// </summary>
    /// <returns>Each slot's card, <c>empty</c> for none, or null for a machine without slots.</returns>
    JsonObject? Cards();

    /// <summary>
    ///  Puts the cards a saved <see cref="Cards"/> lists into their slots, replacing what the launch put there.
    /// </summary>
    /// <param name="cards">The saved cards.</param>
    /// <returns>What could not be restored, one message each.</returns>
    IEnumerable<string> RestoreCards(JsonObject cards);

    /// <summary>
    ///  Gets the devices' part of the frame the panel draws, such as the <c>media</c> in the drives, the <c>disk</c>
    ///  activity, the <c>joysticks</c>, and the cards and modes the panel shows; empty for a machine with none.
    /// </summary>
    /// <returns>A new object.</returns>
    JsonObject State();

    /// <summary>
    ///  Gets the machine's own requests, by DAP command.
    /// </summary>
    IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <summary>
    ///  Gets the machine's front panel, with its lights and switches, or null for a machine without one.
    /// </summary>
    MachinePanel? Panel { get; }

    /// <summary>
    ///  Gets the chips whose registers the Variables view lists under Chips, such as the 64's VIC-II, SID and CIAs;
    ///  none on most machines.
    /// </summary>
    IReadOnlyList<DebugChip> Chips { get; }
}
