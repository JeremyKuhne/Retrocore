// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model100DebugTarget
{
    /// <summary>
    ///  Gets or sets whether the machine runs as fast as it can while the cassette's motor moves a tape.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the motor moves a tape that plays or records, unless the launch asks
    ///   not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastCassette && _machine.Bus.CassetteDrive.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (Trs80Model100CassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (Trs80Model100CassetteDrive cassette, "record"):
                // A recording is a WAV file; a .BA, .DO or .CO file of it is saved with Save As.
                if (path is not null && Trs80Model100FileTapeCodec.IsFileFormat(Path.GetExtension(path)))
                {
                    throw new ArgumentException(
                        $"A recording is a .wav file: record to one, then save its {Path.GetExtension(path).ToUpperInvariant()} file with Save As.");
                }

                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                Trs80Model100Tape blank = new();
                string full = TapeMedia.Record(path, blank, new Trs80Model100TapeCodec(), args.Bool("new") == true, MediaActions.Authorized(args));
                cassette.Eject();
                cassette.Record(blank, full);
                break;
            case (Trs80Model100CassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            case (Trs80Model100DiskDrive, "insert"):
                InsertDisk(path ?? throw new ArgumentException("path is required."));
                break;
            case (Trs80Model100DiskDrive drive, "eject"):
                drive.Eject();
                break;
            case (Trs80Model100DiskDrive drive, "writeProtect"):
                bool writeProtected = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                TpddVolume volume = drive.Drive.Volume ?? throw new ArgumentException($"{drive.Info.Name} is empty.");
                volume.IsWriteProtected = writeProtected;
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <summary>
    ///  Puts a tape in the recorder, to play once the ROM runs the motor: a WAV file's, or one of a <c>.ba</c>,
    ///  <c>.do</c> or <c>.co</c> file, as CSAVE, SAVE "CAS:" or CSAVEM would write it (<see
    ///  cref="Trs80Model100TapeFiles"/>).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The new tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A
    ///   changed recording in the recorder is asked about first, as a changed disk is (<see cref="MediaActions"/>). A
    ///   file's tape is named by the file's first six characters that are not spaces or dots, in capitals, and saves as
    ///   the file again; a <c>.do</c> file's text is taken to its first <c>$1A</c>.
    ///  </para>
    /// </remarks>
    /// <param name="path">The WAV, <c>.ba</c>, <c>.do</c> or <c>.co</c> file.</param>
    /// <exception cref="ArgumentException">
    ///  The file does not exist, or its name or bytes are not a Model 100 file's.
    /// </exception>
    /// <exception cref="InvalidDataException">The file is not a PCM or float WAV file.</exception>
    internal void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        if (!File.Exists(full)) { throw new ArgumentException($"The tape {full} does not exist."); }
        byte[] bytes = File.ReadAllBytes(full);
        string extension = Path.GetExtension(full);
        Trs80Model100Tape tape;
        IImageCodec codec;
        if (Trs80Model100FileTapeCodec.IsFileFormat(extension))
        {
            // The tape's name is the file's first six characters that are not spaces or dots.
            string name = Trs80Model100TapeFiles.NameFrom(Path.GetFileNameWithoutExtension(full));
            codec = new Trs80Model100FileTapeCodec(extension);
            tape = Trs80Model100TapeFiles.ToTape([new(name, codec.Format, bytes)]);
        }
        else
        {
            tape = Trs80Model100Tape.FromWave(bytes);
            codec = new Trs80Model100TapeCodec();
        }

        MediaActions.Register(tape, full, codec, bytes);
        _machine.Bus.CassetteDrive.Eject();
        _machine.Bus.CassetteDrive.Play(tape, full, codec.Format);
    }

    // retro/media: the cassette's tapes (the default), and the Portable Disk Drive's disks or folder.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IDevice device = (args.String("device") ?? "cassette") switch
        {
            "cassette" => _machine.Bus.CassetteDrive,
            "tpdd" or "disk" => _machine.Bus.Serial.DiskDrive,
            _ => throw new ArgumentException("device must be cassette or tpdd (disk).")
        };

        // The host keeps a changed recording or disk for Undo only after the machine has acted.
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState()
    {
        Trs80Model100CassetteDrive drive = _machine.Bus.CassetteDrive;
        JsonObject cassette = new()
        {
            ["path"] = drive.Media?.Label,
            ["recording"] = drive.Transport.Mode == TapeMode.Recording,
            ["motor"] = drive.Transport.Motor,
            ["atEnd"] = _machine.Bus.Cassette.AtEnd
        };

        Trs80Model100DiskDrive disk = _machine.Bus.Serial.DiskDrive;
        JsonObject tpdd = new()
        {
            ["path"] = disk.Media?.Label,
            ["format"] = disk.Media?.Format,
            ["writeProtected"] = disk.Media?.WriteProtected
        };

        return new JsonObject { ["cassette"] = cassette, ["tpdd"] = tpdd };
    }
}
