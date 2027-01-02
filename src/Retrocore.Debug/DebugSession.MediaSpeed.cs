// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    private MediaSpeedPolicy? _mediaSpeed;
    private JsonObject? _bootMediaSpeed;
    private string? _tapeSpeedFallback;
    private string? _diskSpeedFallback;

    private MediaSpeedPolicy MediaSpeedSettings => _mediaSpeed ?? throw new InvalidOperationException("No machine has been launched.");

    private JsonObject MediaSpeedRequest(JsonObject args)
    {
        if (args["mode"] is { } mode)
        {
            bool tape = args.String("kind") switch
            {
                "tape" => true,
                "disk" => false,
                _ => throw new ArgumentException("Media speed kind must be tape or disk.")
            };

            MediaSpeedSettings.Set(tape, MediaSpeedPolicy.Parse(mode));
            _paceAgain = true;
            if (_run is not { IsCancellationRequested: false }) { NotifyFrame(running: false); }
        }

        return MediaSpeedSettings.ToJson();
    }

    private void ConfigureMediaSpeed((MediaSpeed? Tape, MediaSpeed? Disk) settings)
    {
        _mediaSpeed = new(Target);
        _mediaSpeed.Apply(settings);
        _bootMediaSpeed = null;
        _tapeSpeedFallback = _diskSpeedFallback = null;
    }

    private void NotifyMediaSpeed()
    {
        NotifyMediaSpeed(tape: true, MediaSpeedSettings.Tape, ref _tapeSpeedFallback);
        NotifyMediaSpeed(tape: false, MediaSpeedSettings.Disk, ref _diskSpeedFallback);
    }

    private void NotifyMediaSkip(IDevice device)
    {
        bool tape = device is ITapeDrive;
        if (tape) { _tapeSpeedFallback = null; }
        else { _diskSpeedFallback = null; }
        Notify("retro/mediaSpeed", WithIdentity(MediaSpeedPolicy.Outcome(
            tape, MediaSpeed.Skip, MediaSpeed.Skip, device.Id)));
    }

    // Frozen bytes and queued input can affect the loader; automation observes every instruction, and a watchpoint every
    // write, so a transfer doesn't skip while any of them is there, but for a disk controller that leaves out its own waits.
    private bool HostAllowsMediaSkip => _frozen.Count == 0 && _interaction is null && _typing.Count == 0 && _watches.Count == 0;

    private JsonObject MediaSpeedFrame()
    {
        JsonObject state = MediaSpeedSettings.ToJson();
        state["boot"] = _bootMediaSpeed?.DeepClone();
        state["tapeFallback"] = MediaSpeedSettings.FallBack(tape: true, HostAllowsMediaSkip) is not null;
        state["diskFallback"] = MediaSpeedSettings.FallBack(tape: false, HostAllowsMediaSkip) is not null;
        return state;
    }

    private void NotifyMediaSpeed(bool tape, MediaSpeed requested, ref string? lastDevice)
    {
        string? device = MediaSpeedSettings.FallBack(tape, HostAllowsMediaSkip)?.Id;
        if (device == lastDevice) { return; }
        lastDevice = device;
        if (device is not null)
        {
            Notify("retro/mediaSpeed", WithIdentity(MediaSpeedPolicy.Outcome(tape, requested, MediaSpeed.Fast, device, "unsupportedOperation")));
        }
    }
}
