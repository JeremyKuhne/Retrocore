// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Sol;

/// <summary>
///  One of the Sol's two cassette recorders (Recorder 1 or Recorder 2), moving immediately whenever its motor relay on
///  port <c>$FA</c> is energized (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.5.5 pp. VIII-33..37;
///  schematic <c>102002</c>, Sheet 5, p. X-18).
/// </summary>
public sealed class SolCassetteDrive : ITapeDrive, IMediumSlot
{
    private const long MasterNumerator = 22_500_000;

    private readonly SolCassette _cassette;
    private readonly bool _second;

    private string _label = string.Empty;
    private string _format = LevelTapeCodec.Name;
    private long _frame;
    private long _sampleAccumulator;
    private long _recorded;

    /// <summary>
    ///  Creates one Sol cassette recorder device.
    /// </summary>
    /// <param name="cassette">The owning CUTS cassette interface.</param>
    /// <param name="second"><see langword="false"/> for Recorder 1; <see langword="true"/> for Recorder 2.</param>
    internal SolCassetteDrive(SolCassette cassette, bool second)
    {
        _cassette = cassette;
        _second = second;

        string number = second ? "2" : "1";
        Id = second ? "cassette2" : "cassette1";
        Info = new()
        {
            Name = $"Cassette {number}",
            ShortName = $"Tape{number}",
            Description = "Cassette recorder",
            Controller = "the CUTS cassette interface, ports $FA and $FB",
            Formats = ["wav", "svt", "ent"],
            SaveFormats = ["wav"],
            Blanks = [BlankMedium.RecordingTape("wav")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save,
        };
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets whether this recorder is playing, recording, or stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets the mounted tape, or <see langword="null"/> when the deck is empty.
    /// </summary>
    public LevelTape? Tape { get; private set; }

    /// <summary>
    ///  Gets the current comparator level read from the playing tape, resting high (<see langword="true"/>) at or
    ///  past the end of the tape.
    /// </summary>
    public bool Input { get; private set; } = true;

    /// <summary>
    ///  Gets whether this recorder holds a playing tape with samples remaining.
    /// </summary>
    public bool IsPlayingActive => Mode == TapeMode.Playing && Tape is { } tape && _frame < tape.Frames;

    /// <summary>
    ///  Gets the current sample position during playback, or the total recorded sample count during recording.
    /// </summary>
    public long Position => Tape is { } tape
        ? Mode == TapeMode.Recording ? tape.Frames : Math.Min(_frame, tape.Frames)
        : 0;

    /// <summary>
    ///  Gets the mounted tape's length in samples.
    /// </summary>
    public long Length => Tape?.Frames ?? 0;

    /// <inheritdoc/>
    public MediaState? Media => Tape is { } tape
        ? new(_label, _format, WriteProtected: Mode != TapeMode.Recording, Changed: tape.IsDirty)
        : null;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (!Motor || Mode == TapeMode.Stopped)
            {
                return DeviceActivity.Idle;
            }

            if (Mode == TapeMode.Recording)
            {
                return DeviceActivity.Writing;
            }

            return IsPlayingActive ? DeviceActivity.Reading : DeviceActivity.Idle;
        }
    }

    /// <inheritdoc/>
    public TapeTransport Transport => new(Motor, Mode, Position, Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    private bool Motor => _second ? _cassette.Tape2Motor : _cassette.Tape1Motor;

    /// <summary>
    ///  Inserts a tape to play from its beginning whenever this recorder's motor runs.
    /// </summary>
    /// <param name="tape">The tape to play.</param>
    /// <param name="label">The host-visible label for the tape.</param>
    /// <param name="format">
    ///  The mounted medium format name (for example, <c>"WAV"</c>, <c>"SVT"</c>, or <c>"ENT"</c>).
    /// </param>
    public void Play(LevelTape tape, string label, string format = LevelTapeCodec.Name)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        Tape = tape;
        Mode = TapeMode.Playing;
        Input = tape.Level(0);
        _label = label;
        _format = string.IsNullOrWhiteSpace(format) ? LevelTapeCodec.Name : format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Decodes a <c>.wav</c> recording and inserts it for playback whenever this recorder's motor runs.
    /// </summary>
    /// <param name="wave">The raw <c>.wav</c> file bytes.</param>
    /// <param name="label">The host-visible label for the tape.</param>
    public void PlayWave(ReadOnlySpan<byte> wave, string label) => Play(LevelTape.FromWave(wave), label);

    /// <summary>
    ///  Inserts a tape to record onto whenever this recorder's motor runs.
    /// </summary>
    /// <param name="tape">The target tape (a blank tape, or an existing tape to append to).</param>
    /// <param name="label">The host-visible label for the tape.</param>
    public void Record(LevelTape tape, string label)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        Tape = tape;
        Mode = TapeMode.Recording;
        _label = label;
        _format = LevelTapeCodec.Name;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Inserts a new blank tape to record onto whenever this recorder's motor runs.
    /// </summary>
    /// <param name="label">The host-visible label for the tape.</param>
    public void Record(string label) => Record(new LevelTape(), label);

    /// <summary>
    ///  Stops transport and ejects the mounted tape.
    /// </summary>
    /// <returns>The ejected tape, or <see langword="null"/> if the deck was empty.</returns>
    public LevelTape? Eject()
    {
        LevelTape? tape = Tape;
        Stop();
        MountGeneration = MountGenerations.Next();
        return tape;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Tape is not { } tape)
        {
            throw new InvalidOperationException($"There is no tape in {Info.Name}.");
        }

        _label = label;
        _format = format;
        if (whole)
        {
            tape.MarkSaved();
        }
        else
        {
            tape.MarkChanged();
        }
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) =>
        Play(
            medium as LevelTape
                ?? throw new ArgumentException(
                    $"{Info.Name} does not take a {medium?.GetType().Name}.",
                    nameof(medium)),
            label,
            format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Advances the mounted tape by one CPU clock state while its motor is energized.
    /// </summary>
    /// <param name="modulatorOutput">The current CUTS modulator output level to record.</param>
    internal void Tick(bool modulatorOutput)
    {
        if (Tape is not { } tape || Mode == TapeMode.Stopped)
        {
            return;
        }

        _sampleAccumulator += 11L * tape.SampleRate;
        if (_sampleAccumulator < MasterNumerator)
        {
            return;
        }

        _sampleAccumulator -= MasterNumerator;
        _frame++;

        if (Mode == TapeMode.Playing)
        {
            Input = tape.Level(_frame);
        }
        else if (_frame != _recorded)
        {
            tape.Append(_frame - _recorded, modulatorOutput);
            _recorded = _frame;
        }
    }

    private void Stop()
    {
        Mode = TapeMode.Stopped;
        Tape = null;
        _label = string.Empty;
        _format = LevelTapeCodec.Name;
        _frame = 0;
        _sampleAccumulator = 0;
        _recorded = 0;
        Input = true;
    }
}
