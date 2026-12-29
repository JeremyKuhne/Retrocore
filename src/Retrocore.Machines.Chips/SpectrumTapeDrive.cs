// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A cassette recorder as a device, for the machines whose tapes are blocks of a TZX image, the Spectrum, the ZX80,
///  the ZX81, the Jupiter Ace and the Amstrad CPC: a tape played or recorded, or a <c>.wav</c> recording played.
/// </summary>
/// <param name="recorder">The recorder.</param>
/// <param name="info">What the device is.</param>
/// <param name="format">The format of a new tape's image.</param>
public abstract class SpectrumTapeDrive(ISpectrumTapeRecorder recorder, DeviceInfo info, string format)
    : ITapeDrive, IMediumSlot
{
    private SpectrumTape? _tape;
    private WaveTape? _wave;
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Gets the format of a new tape's image.
    /// </summary>
    public string NewFormat { get; } = format;

    /// <inheritdoc/>
    public string Id => "cassette";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info => info;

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
                ? new(_label, _format, WriteProtected: recorder.Mode != TapeMode.Recording, Changed: tape.IsDirty)
                : null;
        }
    }

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (!recorder.IsMoving) { return DeviceActivity.Idle; }
            return recorder.Mode switch
            {
                TapeMode.Playing => DeviceActivity.Reading,
                TapeMode.Recording => DeviceActivity.Writing,
                _ => DeviceActivity.Idle
            };
        }
    }

    /// <inheritdoc/>
    public TapeTransport Transport => new(recorder.IsMoving, recorder.Mode, recorder.Position, recorder.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => (IMedium?)_wave ?? _tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Puts a tape in and presses PLAY.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format of its image, or null for a new tape's.</param>
    /// <exception cref="InvalidDataException">The tape has a block that can't be played.</exception>
    public void Play(SpectrumTape tape, string label, string? format = null)
    {
        recorder.Play(tape);
        Set(tape, wave: null, label, format ?? NewFormat);
    }

    /// <summary>
    ///  Puts a recording in and presses PLAY.
    /// </summary>
    /// <param name="recording">The recording.</param>
    /// <param name="label">Its name, for display.</param>
    public void Play(WaveTape recording, string label)
    {
        recorder.Play(recording);
        Set(tape: null, recording, label, WaveTapeCodec.Name);
    }

    /// <summary>
    ///  Puts a tape in and presses RECORD.
    /// </summary>
    /// <param name="tape">The tape, which recording appends to.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">The format of its image, or null for a new tape's.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void Record(SpectrumTape tape, string label, string? format = null)
    {
        recorder.Record(tape);
        Set(tape, wave: null, label, format ?? NewFormat);
    }

    /// <summary>
    ///  Takes the tape or recording out.
    /// </summary>
    /// <returns>The tape or recording, or null.</returns>
    public IMedium? Eject()
    {
        IMedium? medium = ((IMediumSlot)this).Medium;
        recorder.Stop();
        Set(tape: null, wave: null, "", "");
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
