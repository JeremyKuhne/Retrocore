// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's cassette recorder as a device: a <c>.cas</c> tape played or recorded at 1500 baud, or a
///  <c>.wav</c> recording played.
/// </summary>
/// <remarks>
///  <para>
///   A tape saves as <c>.cas</c> or as <c>.wav</c>, the sound it plays (<see cref="CocoTapeCodec"/>); a recording saves
///   as the file it is, or as <c>.cas</c>, the blocks Color BASIC reads from it.
///  </para>
/// </remarks>
public sealed class CocoCassetteDrive : ITapeDrive, IMediumSlot
{
    private readonly CocoCassette _cassette;
    private readonly CocoBus _bus;
    private CassetteImage? _tape;
    private WaveTape? _wave;
    private string _label = "";
    private string _format = "CAS";

    /// <summary>
    ///  Builds the device over the bus's cassette.
    /// </summary>
    /// <param name="bus">The bus, whose PIA 1 runs the motor.</param>
    internal CocoCassetteDrive(CocoBus bus)
    {
        _bus = bus;
        _cassette = bus.Cassette;
        Info = new()
        {
            Name = "Cassette",
            Description = "Cassette recorder, 1500 baud",
            Controller = "PIA 1: PA0 reads the tape, the DAC writes it, and CA2 runs the motor",
            Formats = ["cas", "wav"],
            SaveFormats = ["cas", "wav"],
            Blanks = [BlankMedium.RecordingTape("cas", "wav")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        };
    }

    /// <inheritdoc/>
    public string Id => "cassette";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the tape in the recorder, or null.
    /// </summary>
    public CassetteImage? Tape => _cassette.Mode == TapeMode.Stopped ? null : _tape;

    /// <summary>
    ///  Gets the recording in the recorder, or null.
    /// </summary>
    public WaveTape? Recording => _cassette.Mode == TapeMode.Stopped ? null : _wave;

    /// <inheritdoc/>
    public MediaState? Media
    {
        get
        {
            if (Recording is { } wave) { return new(_label, _format, WriteProtected: true, Changed: wave.IsDirty); }
            if (Tape is not { } tape) { return null; }
            bool recording = _cassette.Mode == TapeMode.Recording;
            return new(_label, _format, WriteProtected: !recording, Changed: tape.IsDirty);
        }
    }

    /// <inheritdoc/>
    public DeviceActivity Activity => !_bus.CassetteMotor || _cassette.Mode == TapeMode.Stopped
        ? DeviceActivity.Idle
        : _cassette.Mode == TapeMode.Recording ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public TapeTransport Transport => new(
        _bus.CassetteMotor,
        _cassette.Mode,
        _cassette.Position,
        _cassette.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => (IMedium?)Recording ?? Tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Puts a tape in and presses PLAY.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">Its image's format, <c>CAS</c> or <c>WAV</c>, for display.</param>
    public void Play(CassetteImage tape, string label, string format = "CAS")
    {
        _cassette.Play(tape);
        _tape = tape;
        _wave = null;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Puts a recording in and presses PLAY.
    /// </summary>
    /// <param name="recording">The recording.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format of the file it comes from, <c>WAV</c> or <c>CAS</c>, for display.</param>
    public void Play(WaveTape recording, string label, string format = "WAV")
    {
        _cassette.Play(recording);
        _tape = null;
        _wave = recording;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Puts a tape in and presses RECORD.
    /// </summary>
    /// <param name="tape">The tape, which recording appends to.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format its file is written in, <c>CAS</c> or <c>WAV</c>, for display.</param>
    public void Record(CassetteImage tape, string label, string format = "CAS")
    {
        _cassette.Record(tape);
        _tape = tape;
        _wave = null;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Takes the tape or recording out.
    /// </summary>
    /// <returns>The tape or recording, or null.</returns>
    public IMedium? Eject()
    {
        IMedium? tape = ((IMediumSlot)this).Medium;
        _cassette.Stop();
        _tape = null;
        _wave = null;
        _label = "";
        MountGeneration = MountGenerations.Next();
        return tape;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (((IMediumSlot)this).Medium is not { } tape)
        {
            throw new InvalidOperationException("There is no tape in the recorder.");
        }

        _label = label;
        _format = format;
        if (whole) { tape.MarkSaved(); } else { tape.MarkChanged(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays from its start, as a recording put back from the recovery journal or for Undo is there for
    ///   <c>CLOAD</c>; it keeps its changes until it is saved.
    ///  </para>
    /// </remarks>
    public void Mount(IMedium medium, string label, string format)
    {
        switch (medium)
        {
            case CassetteImage tape:
                Play(tape, label, format);
                break;
            case WaveTape recording:
                Play(recording, label, format);
                break;
            default:
                throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium));
        }
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();
}
