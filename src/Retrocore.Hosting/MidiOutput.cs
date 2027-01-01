// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Runtime.Versioning;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Where a launch has a machine's MIDI OUT go beside its file: a MIDI device of the host's, or why there is none.
/// </summary>
internal sealed class MidiOutput : DisposableBase
{
    private const string Automatic = "auto";

    // What the name of an MT-32, real or not, has in it.
    private const string Preferred = "MT-32";

    private readonly string _description;

    private MidiOutput(MidiPlayer? player, string description)
    {
        Player = player;
        _description = description;
    }

    /// <summary>
    ///  Gets the player, or null when there is no device.
    /// </summary>
    internal MidiPlayer? Player { get; }

    /// <summary>
    ///  Gets the device's name, or why there is none.
    /// </summary>
    internal string Description =>
        Player?.Error is { } error ? $"{_description} can't be used: {error}" : _description;

    /// <summary>
    ///  Finds the device that a launch's <c>midiOut</c> names.
    /// </summary>
    /// <param name="name">
    ///  <c>none</c>, <c>auto</c>, or a part of a device's name. <c>auto</c> takes an MT-32, or the first device.
    /// </param>
    /// <param name="machineSeconds">Gets the machine's time, from any thread.</param>
    /// <returns>The output, or null for <c>none</c>.</returns>
    /// <remarks>
    ///  <para>
    ///   A machine starts without its device, as it does with no printer: a device can be busy or unplugged.
    ///  </para>
    /// </remarks>
    internal static MidiOutput? Create(string? name, Func<double> machineSeconds)
    {
        if (name is null or "" or "none") { return null; }
        if (!OperatingSystem.IsWindows()) { return new(player: null, "MIDI devices work only on Windows so far"); }
        string[] names = WindowsMidiPort.GetNames();
        int index = Choose(names, name);
        if (index < 0)
        {
            return new(
                player: null,
                names.Length == 0 ? "this computer has no MIDI device" : $"no MIDI device is named {name}");
        }

        string device = names[index];
        return new(new(() => OpenDevice(device), machineSeconds), device);
    }

    // Its place may have changed since the machine was made, as others come and go.
    [SupportedOSPlatform("windows")]
    private static WindowsMidiPort OpenDevice(string device)
    {
        int index = Array.IndexOf(WindowsMidiPort.GetNames(), device);
        return index >= 0 ? WindowsMidiPort.Open(index) : throw new Win32Exception("it isn't there any more");
    }

    /// <summary>
    ///  Chooses a device by what a launch names.
    /// </summary>
    /// <param name="names">The devices' names.</param>
    /// <param name="name"><c>auto</c> or a part of a name.</param>
    /// <returns>The device's place, or -1 for none.</returns>
    internal static int Choose(string[] names, string name)
    {
        if (name != Automatic)
        {
            int exact = Array.FindIndex(names, other => other.Equals(name, StringComparison.OrdinalIgnoreCase));
            return exact >= 0 ? exact : Find(name);
        }

        int preferred = Find(Preferred);
        return preferred >= 0 ? preferred : names.Length == 0 ? -1 : 0;

        int Find(string part) =>
            Array.FindIndex(names, other => other.Contains(part, StringComparison.OrdinalIgnoreCase));
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { Player?.Dispose(); }
    }
}
