// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Globalization;

namespace Retrocore.Desktop;

/// <summary>
///  A device as the machine's tab shows it, read from the machine at one moment: what <c>retro/devices</c> gives
///  the extension's Drives view.
/// </summary>
/// <param name="Id">The device's id.</param>
/// <param name="Kind">What kind of device it is.</param>
/// <param name="Info">Its name, description, controller, formats, operations and geometry.</param>
/// <param name="Media">Its media, or null when empty.</param>
/// <param name="Activity">What it is doing.</param>
/// <param name="Head">A disk drive's head, or null.</param>
/// <param name="Transport">A tape drive's transport, or null.</param>
/// <param name="Blocks">Block storage's size and last block, or null.</param>
/// <param name="Generation">The mount generation of a drive whose medium the host saves, or null.</param>
/// <param name="Output">A printer's or serial port's bytes held for a file and written to it, or null.</param>
internal sealed record DeviceState(
    string Id,
    DeviceKind Kind,
    DeviceInfo Info,
    MediaState? Media,
    DeviceActivity Activity,
    DiskHead? Head,
    TapeTransport? Transport,
    (long Count, long? Last)? Blocks,
    int? Generation = null,
    (int Held, long Written)? Output = null)
{
    /// <summary>
    ///  Gets whether the drive's changed disk or tape is one the recovery journal kept from the machine's last run.
    /// </summary>
    internal bool Kept { get; init; }

    /// <summary>
    ///  Gets whether the image explorer can open what is in the drive.
    /// </summary>
    internal bool CanBrowse { get; init; }

    /// <summary>
    ///  Gets how the recovery journal keeps the drive's changed disk or tape while the machine runs, or null when it
    ///  keeps none: no journal, a disk no image gave, as a DOS launch's, or a disk in a drive that takes no inserts.
    /// </summary>
    internal MediumRecovery? Recovery { get; init; }

    /// <summary>
    ///  Gets the name of the archive the disk or tape's image is in, or null.
    /// </summary>
    internal string? Archive { get; init; }

    /// <summary>
    ///  Gets whether the machine has a folder of its own, where a disk from an archive is saved as its own copy.
    /// </summary>
    internal bool KeepsCopies { get; init; }

    /// <summary>
    ///  Gets whether a cartridge is fixed at launch.
    /// </summary>
    internal bool LaunchOnly { get; init; }

    /// <summary>
    ///  Gets whether a cartridge change still needs a machine reset.
    /// </summary>
    internal bool ResetRequired { get; init; }

    /// <summary>
    ///  Gets whether changing the cartridge now would require a reset.
    /// </summary>
    internal bool ResetOnChange { get; init; }

    /// <summary>
    ///  Gets whether a change to the cartridge slot resets the machine itself.
    /// </summary>
    internal bool ResetsMachine { get; init; }

    /// <summary>
    ///  Gets the cartridge's board, when known.
    /// </summary>
    internal string? Board { get; init; }

    /// <summary>
    ///  Gets the cartridge's source, when known.
    /// </summary>
    internal string? Source { get; init; }

    /// <summary>
    ///  Gets the cartridge source's hash, when known.
    /// </summary>
    internal string? SourceHash { get; init; }

    /// <summary>
    ///  Reads a device.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <returns>Its state now.</returns>
    internal static DeviceState Of(IDevice device)
    {
        ICartridgeSlot? cartridge = device as ICartridgeSlot;
        return new(
            device.Id,
            device.Kind,
            device.Info,
            device.Media,
            device.Activity,
            device is IDiskDrive drive ? drive.Head : null,
            device is ITapeDrive tape ? tape.Transport : null,
            device is IBlockStorage storage ? (storage.BlockCount, storage.LastBlock) : null,
            device is IMediumSlot slot ? slot.MountGeneration : cartridge?.MountGeneration,
            device is IOutputDevice output ? (output.Held.Length, output.Written) : null)
        {
            CanBrowse = MediaActions.CanBrowse(device),
            Archive = device is IMediumSlot { Medium: { } medium } ? MediaActions.Source(medium)?.Archive : null,
            KeepsCopies = MediaActions.HomeOf(device) is not null,
            LaunchOnly = cartridge?.Capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly) == true,
            ResetRequired = cartridge?.ResetRequired == true,
            ResetOnChange = cartridge?.Capabilities.HasFlag(CartridgeSlotCapabilities.ResetRequired) == true,
            ResetsMachine = cartridge?.Capabilities.HasFlag(CartridgeSlotCapabilities.ResetsMachine) == true,
            Board = cartridge?.Board,
            Source = cartridge?.Source,
            SourceHash = cartridge?.SourceHash
        };
    }

    /// <summary>
    ///  Gets whether the device can do an operation.
    /// </summary>
    /// <param name="operation">The operation.</param>
    /// <returns>True when it can.</returns>
    internal bool Can(MediaOperations operation) =>
        !(Kind == DeviceKind.Cartridge && LaunchOnly && operation is MediaOperations.Insert or MediaOperations.Eject)
            && (Info.Operations & operation) != 0;

    /// <summary>
    ///  Gets the one-line summary after the device's name: its media, where it is and what it is doing, as the
    ///  extension's Drives view writes it.
    /// </summary>
    internal string Summary
    {
        get
        {
            if (Kind == DeviceKind.Cartridge)
            {
                List<string> cartridge = [Media is { } mounted ? FileName(mounted) : "empty"];
                if (LaunchOnly) { cartridge.Add("launch-only"); }
                if (ResetRequired) { cartridge.Add("reset to start"); }
                if (Source == "overlay") { cartridge.Add("loaded program"); }
                return string.Join(" · ", cartridge);
            }

            List<string> parts = [Media is { } media ? FileName(media) : Output is null ? "empty" : "no file"];
            if (Head is { } head)
            {
                parts.Add($"track {TrackText(head.Track)}" + (Info.Sides > 1 ? $" side {head.Side}" : "") + (head.Sector is { } sector ? $" sector {sector}" : ""));
            }

            if (Transport is { } transport && Media is not null)
            {
                parts.Add($"{transport.Position:N0} of {transport.Length:N0} bytes");
            }

            if (Blocks is { Last: { } last }) { parts.Add($"block {last}"); }
            if (Output is { } output)
            {
                if (output.Written != 0) { parts.Add($"{output.Written:N0} bytes written"); }
                if (output.Held != 0) { parts.Add($"{output.Held:N0} bytes held"); }
                if (Media?.Warning is not null) { parts.Add("⚠ the file could not be written"); }
            }

            if (Media?.WriteProtected == true) { parts.Add("read-only"); }
            if (Media?.Changed == true) { parts.Add("changed"); }
            if (Media?.Changed == true && Kept) { parts.Add("kept from the last run"); }
            // Marked as a warning, as the Drives view marks the row, since its changes would not survive a crash.
            if (Media?.Changed == true && Recovery is { Behind: true }) { parts.Add("⚠ recovery behind"); }
            if (Activity != DeviceActivity.Idle)
            {
                parts.Add(Activity.ToString().ToLowerInvariant());
            }
            else if (Head?.Motor == true || Transport?.Motor == true)
            {
                parts.Add("motor on");
            }

            return string.Join(" · ", parts);
        }
    }

    /// <summary>
    ///  Gets where the drive is on what is in it, such as <c>Track 17</c>, or nothing for an empty one.
    /// </summary>
    internal string Status
    {
        get
        {
            if (Media is null) { return ""; }
            if (Head is { } head) { return $"Track {TrackText(head.Track)}"; }
            if (Transport is { } transport) { return $"{transport.Position:N0} of {transport.Length:N0}"; }
            return Blocks is { Last: { } last } ? $"Block {last:N0}" : "";
        }
    }

    /// <summary>
    ///  Gets the device as it is while the machine is off. A drive is built as it starts, with its motor on and its head
    ///  on some track, and neither says anything until then.
    /// </summary>
    /// <returns>The device, doing nothing.</returns>
    internal DeviceState WithPowerOff() => this with
    {
        Head = null,
        Activity = DeviceActivity.Idle,
        Transport = Transport is { } transport ? transport with { Motor = false } : null
    };

    /// <summary>
    ///  Gets whether the disk spins or the tape moves.
    /// </summary>
    internal bool IsMoving => Activity != DeviceActivity.Idle || Head?.Motor == true || Transport?.Motor == true;

    private static string TrackText(double track) => track == Math.Floor(track)
        ? ((int)track).ToString(CultureInfo.CurrentCulture)
        : track.ToString("0.00", CultureInfo.CurrentCulture);

    /// <summary>
    ///  Gets the detail rows under the device, as the extension's Drives view lists them.
    /// </summary>
    internal IReadOnlyList<(string Detail, string Value)> Details
    {
        get
        {
            List<(string, string)> rows =
            [
                (Output is null ? "Media" : "File", Media is { } media ? $"{media.Label} ({media.Format})" : "none"),
                ("Activity", Activity.ToString().ToLowerInvariant()),
            ];

            if (Kind == DeviceKind.Cartridge)
            {
                if (Board is { } board) { rows.Add(("Board", board)); }
                if (Source is { } source)
                {
                    rows.Add(("Source", source == "overlay" ? "loaded program (in memory)" : source));
                }

                rows.Add(("Reset", ResetRequired ? "reset to start" : LaunchOnly ? "launch-only; restart to change it"
                    : ResetOnChange ? "required after a change" : ResetsMachine ? "a change resets the machine" : "not required"));

                rows.Add(("Save", "ROM-only; not saved back"));
            }
            else if (Media is { } loaded && Output is null)
            {
                if (Archive is { } archive)
                {
                    rows.Add(("Library", $"{archive} (archive; {(KeepsCopies ? "saves to this machine's own copy" : "use Save As")})"));
                }

                rows.Add(("Write protected", loaded.WriteProtected ? "yes" : "no"));
                rows.Add(("Changed", loaded.Changed ? Kept ? "yes (from last run)" : "yes (unsaved)" : "no"));
                if (loaded.Changed && RecoveryLine(DateTime.Now) is { } recovery) { rows.Add(("Recovery", recovery)); }
            }

            if (Head is { } head)
            {
                rows.Add(("Motor", head.Motor ? "on" : "off"));
                rows.Add(("Selected", head.Selected ? "yes" : "no"));
                rows.Add(("Track", head.Track.ToString(CultureInfo.CurrentCulture)));
                if (Info.Sides > 1) { rows.Add(("Side", head.Side.ToString(CultureInfo.CurrentCulture))); }
                if (head.Sector is { } sector) { rows.Add(("Sector", sector.ToString(CultureInfo.CurrentCulture))); }
            }

            if (Transport is { } transport)
            {
                rows.Add(("Motor", transport.Motor ? "on" : "off"));
                rows.Add(("Mode", transport.Mode.ToString().ToLowerInvariant()));
                rows.Add(("Position", $"{transport.Position:N0} of {transport.Length:N0} bytes"));
            }

            if (Blocks is { } blocks)
            {
                rows.Add(("Blocks", blocks.Count.ToString("N0", CultureInfo.CurrentCulture)));
                rows.Add(("Last block", blocks.Last is { } last ? last.ToString(CultureInfo.CurrentCulture) : "none yet"));
            }

            if (Output is { } sent)
            {
                rows.Add(("Written", $"{sent.Written:N0} bytes"));
                rows.Add(("Held", $"{sent.Held:N0} bytes buffered"));
            }

            rows.Add(("Device", Info.Description));
            rows.Add(("Controller", Info.Controller));
            if (Info.Tracks > 0)
            {
                rows.Add(("Geometry", $"{Info.Tracks} tracks, {Info.Sides} side{(Info.Sides == 1 ? "" : "s")}"));
            }

            if (Info.Formats.Count > 0)
            {
                rows.Add(("Formats", string.Join(", ", Info.Formats.Select(format => "." + format))));
            }

            return rows;
        }
    }

    /// <summary>
    ///  Gets what the drive's row says of how the recovery journal keeps its changed disk or tape, as the extension's
    ///  Drives view says it, or null when it keeps none yet.
    /// </summary>
    /// <param name="now">The time now, local, for saying when it was kept.</param>
    /// <returns>The line, or null.</returns>
    internal string? RecoveryLine(DateTime now)
    {
        if (Recovery is not { } recovery) { return null; }
        string? kept = recovery.LastCheckpoint is { } when ? When(when.ToLocalTime(), now) : null;
        string midWrite = recovery.MidWrite ? ", caught while the drive was writing" : "";
        if (recovery.Behind)
        {
            string why = recovery.Problem is { } problem ? $"the journal could not be written: {problem.TrimEnd('.')}" : "checkpoints are late";
            const string Lost = "would be lost if Retrocore stopped unexpectedly";
            return $"behind: {why}. " + (kept is null ? $"The changes {Lost}" : $"Changes up to {kept} are kept{midWrite}; later ones {Lost}");
        }

        return kept is null ? null : $"kept at {kept}{midWrite}";
    }

    // A time, as a person reads it: 10:52 today, or the date and time.
    private static string When(DateTime time, DateTime now) => time.Date == now.Date
        ? time.ToShortTimeString() + " today"
        : time.ToShortDateString() + " " + time.ToShortTimeString();

    /// <summary>
    ///  Gets a medium's file name, or its format when it has none, as a tape recorded in memory has.
    /// </summary>
    /// <param name="media">The medium.</param>
    /// <returns>The name.</returns>
    internal static string FileName(MediaState media)
    {
        string name = Path.GetFileName(media.Label);
        return name.Length != 0 ? name : media.Format;
    }
}