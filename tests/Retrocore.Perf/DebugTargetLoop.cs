// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Perf;

/// <summary>
///  A machine the debugger runs, built from a launch configuration by <see cref="OffMachine"/>.
/// </summary>
/// <param name="configuration">The launch configuration.</param>
/// <param name="scratch">A file made for this machine alone, deleted once it is disposed, or null.</param>
internal sealed class DebugTargetLoop(JsonObject configuration, string? scratch = null) : MachineLoop
{
    private readonly IDebugTarget _target = Fixed(OffMachine.Build(configuration));

    // The Apple III's clock chip reads the host's time, which a run and a step would read differently; both read a
    // fixed time instead, which stands still, as the cases measure nothing that reads it but the boot's date.
    private static IDebugTarget Fixed(IDebugTarget target)
    {
        if (target is Apple3DebugTarget apple3)
        {
            apple3.Machine.Bus.Clock.Now = static () => new DateTime(2026, 1, 1, 12, 0, 0, DateTimeKind.Local);
        }

        return target;
    }

    /// <inheritdoc/>
    internal override bool DiskBusy
    {
        get
        {
            foreach (IDevice device in _target.Devices.Installed)
            {
                if (device is IDiskDrive or IBlockStorage && device.Activity != DeviceActivity.Idle) { return true; }
            }

            return false;
        }
    }

    /// <inheritdoc/>
    internal override ulong CycleCount => _target.CycleCount;

    /// <inheritdoc/>
    internal override int ClockHertz => _target.ClockHertz;

    /// <inheritdoc/>
    internal override void Run(int cycles) => _target.RunCycles(cycles);

    /// <inheritdoc/>
    internal override void Step() => _target.Processor.StepCycle();

    /// <inheritdoc/>
    internal override void Key(char key)
    {
        if (!_target.Input.Key(key))
        {
            throw new InvalidOperationException($"The machine did not take the key {(int)key}.");
        }
    }

    /// <inheritdoc/>
    internal override string[] Rows() =>
        _target.DisplayState(running: false)["rows"] is JsonArray rows
            ? [.. rows.Select(row => row?.GetValue<string>() ?? "")]
            : throw new InvalidOperationException("The machine's display state has no text rows.");

    /// <inheritdoc/>
    internal override byte Peek(ushort address) => _target.Processor.Peek(address);

    /// <inheritdoc/>
    internal override void Poke(ushort address, byte value) => _target.Processor.Poke(address, value);

    /// <inheritdoc/>
    internal override byte[] Picture() => _target.MainDisplay.Render().ToArray();

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            (_target as IDisposable)?.Dispose();
            if (scratch is not null) { File.Delete(scratch); }
        }

        base.Dispose(disposing);
    }
}
