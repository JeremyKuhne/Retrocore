// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A target's devices and hardware, forwarding to the device members the target overrides on
///  <see cref="DebugTargetBase"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetDevices(DebugTargetBase target) : IDeviceService
{
    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Installed => target.InstalledDevices;

    /// <inheritdoc/>
    public IReadOnlyList<HardwareRow> Hardware() => target.Hardware();

    /// <inheritdoc/>
    public void DeviceAction(IDevice device, string action, JsonObject args) =>
        target.DeviceAction(device, action, args);

    /// <inheritdoc/>
    public void HardwareAction(string id, string action, JsonObject args) =>
        target.HardwareAction(id, action, args);

    /// <inheritdoc/>
    public JsonObject? Cards() => target.Cards();

    /// <inheritdoc/>
    public IEnumerable<string> RestoreCards(JsonObject cards) => target.RestoreCards(cards);

    /// <inheritdoc/>
    public JsonObject State() => target.DeviceState();

    /// <inheritdoc/>
    public IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests => target.Requests;

    /// <inheritdoc/>
    public MachinePanel? Panel => target.Panel;

    /// <inheritdoc/>
    public IReadOnlyList<DebugChip> Chips => target.Chips;
}
