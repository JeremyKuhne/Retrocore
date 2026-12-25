// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's cassette recorder as a device: a <c>.tap</c> or <c>.tzx</c> tape played or recorded, or a
///  <c>.wav</c> recording played.
/// </summary>
public sealed class SpectrumCassetteDrive : ITapeDrive, IMediumSlot
{
    private readonly SpectrumBus _bus;
    private SpectrumTape? _tape;
    private WaveTape? _wave;
    private string _label = "";
    private string _format = SpectrumTapeCodec.Tzx;

    /// <summary>
    ///  Builds the device over the bus's cassette recorder.
    /// </summary>
    /// <param name="bus">The bus.</param>
    internal SpectrumCassetteDrive(SpectrumBus bus)
    {
        _bus = bus;
        Info = new()
        {
            Name = "Cassette",
            Description = "Cassette recorder, which starts when a program listens",
            Controller = "the ULA: bit 3 of port $FE writes the tape and bit 6 reads it",
            Formats = ["tap", "tzx", "wav"],
            SaveFormats = ["tzx", "tap"],
            Blanks = [BlankMedium.RecordingTape("tzx", "tap")],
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
    public SpectrumTape? Tape => _tape;

    /// <summary>
    ///  Gets the recording in the recorder, or null.
    /// </summary>
    public WaveTape? Recording => _wave;

    /// <inheritdoc/>
    public MediaState? Media
    {
        get
        {
            if (_wave is { } wave) { return new(_label, _format, WriteProtected: true, Changed: wave.IsDirty); }
            return _tape is { } tape
                ? new(_label, _format, WriteProtected: Cassette.Mode != TapeMode.Recording, Changed: tape.IsDirty)
                : null;
        }
    }

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (!Cassette.IsMoving) { return DeviceActivity.Idle; }
            return Cassette.Mode switch
            {
                TapeMode.Playing => DeviceActivity.Reading,
                TapeMode.Recording => DeviceActivity.Writing,
                _ => DeviceActivity.Idle
            };
        }
    }

    /// <inheritdoc/>
    public TapeTransport Transport => new(Cassette.IsMoving, Cassette.Mode, Cassette.Position, Cassette.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => (IMedium?)_wave ?? _tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    private SpectrumCassette Cassette => _bus.Cassette;

    /// <summary>
    ///  Puts a tape in and presses PLAY.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format of its image, <c>TZX</c> or <c>TAP</c>.</param>
    /// <exception cref="InvalidDataException">The tape has a block that can't be played.</exception>
    public void Play(SpectrumTape tape, string label, string format = SpectrumTapeCodec.Tzx)
    {
        Cassette.Play(tape);
        Set(tape, wave: null, label, format);
    }

    /// <summary>
    ///  Puts a recording in and presses PLAY.
    /// </summary>
    /// <param name="recording">The recording.</param>
    /// <param name="label">Its name, for display.</param>
    public void Play(WaveTape recording, string label)
    {
        Cassette.Play(recording);
        Set(tape: null, recording, label, WaveTapeCodec.Name);
    }

    /// <summary>
    ///  Puts a tape in and presses RECORD.
    /// </summary>
    /// <param name="tape">The tape, which recording appends to.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format of its image, <c>TZX</c> or <c>TAP</c>.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void Record(SpectrumTape tape, string label, string format = SpectrumTapeCodec.Tzx)
    {
        Cassette.Record(tape);
        Set(tape, wave: null, label, format);
    }

    /// <summary>
    ///  Takes the tape or recording out.
    /// </summary>
    /// <returns>The tape or recording, or null.</returns>
    public IMedium? Eject()
    {
        IMedium? medium = ((IMediumSlot)this).Medium;
        Cassette.Stop();
        Set(tape: null, wave: null, "", SpectrumTapeCodec.Tzx);
        return medium;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (((IMediumSlot)this).Medium is not { } medium)
        {
            throw new InvalidOperationException("There is no tape in the recorder.");
        }

        _label = label;
        _format = format;
        if (whole) { medium.MarkSaved(); } else { medium.MarkChanged(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays from its start, as a recording put back from the recovery journal or for Undo is there to be
    ///   read; it keeps its changes until it is saved.
    ///  </para>
    /// </remarks>
    public void Mount(IMedium medium, string label, string format)
    {
        switch (medium)
        {
            case SpectrumTape tape:
                Play(tape, label, format);
                break;
            case WaveTape recording:
                Play(recording, label);
                break;
            default:
                throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium));
        }
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    private void Set(SpectrumTape? tape, WaveTape? wave, string label, string format)
    {
        _tape = tape;
        _wave = wave;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }
}
