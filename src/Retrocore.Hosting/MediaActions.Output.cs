// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal static partial class MediaActions
{
    // A printer's or serial port's file: record sends what is held, and from then on what the machine sends, to the
    // file at path, only over an explicitly chosen revision; eject closes it, and what comes after is held. The
    // answer has no outcome on success, so the machine's own DeviceAction is not asked.
    private static JsonObject Output(OutputDevice device, string action, JsonObject args)
    {
        switch (action)
        {
            case "record":
                string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                if (Directory.Exists(path) || Path.GetFileName(path).Length == 0)
                {
                    throw new ArgumentException($"{path} is a folder; output needs a file name.");
                }

                if (device.Media is { Warning: null, Label: { } label }
                    && SameFile(ImageWriter.Resolve(path), ImageWriter.Resolve(label)))
                {
                    return [];
                }

                (ImageWrite written, ImageOutputFile? opened) = ImageWriter.OpenOutput(
                    path, TapeMedia.Authorized(args), args.Bool("makeWritable") == true);

                if (DestinationAnswer(device, path, written, args) is { } refused) { return refused; }
                ImageOutputFile file = opened ?? throw new InvalidOperationException($"{path} could not be opened.");
                try
                {
                    file.Commit();
                    file.PublishBackup();
                    device.Detach();
                    device.Attach(file, path, OutputFormat(path));
                    file.Keep();
                }
                catch (Exception exception)
                {
                    if (file.Kept) { throw; }
                    try
                    {
                        file.Abort();
                    }
                    catch (Exception rollback) when (rollback is IOException or UnauthorizedAccessException)
                    {
                        throw new IOException($"{path} could not be restored after {exception.Message}", new AggregateException(exception, rollback));
                    }
                    finally
                    {
                        file.Dispose();
                    }

                    throw;
                }

                return written.Backup is { } backup ? new JsonObject { ["backup"] = backup } : [];
            case "eject":
                device.Detach();
                break;
            case "send" when device.Input is { } input:
                return Send(device, input, args);
            case "stopSending" when device.Input is { } input:
                input.Clear();
                break;
            case "watch" when device.Kind == DeviceKind.SerialPort:
                device.Watched = args.Bool("watching") ?? throw new ArgumentException("watching is required.");
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }

        return [];
    }

    // A replacement-style tape checks its destination before asking about or dropping the tape in it. The machine's
    // write checks again under the image lock, as a file could appear or change after this answer.
    private static JsonObject? RecordingDestination(IDevice device, string path, JsonObject args)
    {
        string full = TapeMedia.Destination(path);
        if (args.Bool("new") == true)
        {
            TapeMedia.RequireNew(full, ImageWriter.Destination(full, authorized: null));
            return null;
        }

        ImageWrite written = ImageWriter.Destination(full, TapeMedia.Authorized(args), args.Bool("makeWritable") == true);
        return DestinationAnswer(device, full, written, args);
    }

    private static JsonObject? DestinationAnswer(IDevice device, string path, ImageWrite written, JsonObject args)
    {
        if (written.Outcome == "written") { return null; }
        if (args["supportsRetrocoreMedia"] is null)
        {
            throw new InvalidOperationException(written.Outcome == "conflict"
                ? $"{path} already exists or changed; send overwrite's sha256 for the revision to replace."
                : $"{path} cannot be written ({written.Reason ?? written.Outcome}). Choose another path.");
        }

        DiskSource? source = (device as IMediumSlot)?.Medium is { } medium ? Source(medium) : null;
        JsonObject answer = Answer(device, written.Outcome, source);
        answer["action"] = "record";
        answer["path"] = path;
        if (written.Outcome == "conflict")
        {
            answer["baseline"] = null;
            answer["current"] = written.Revision?.ToJson();
        }
        else
        {
            answer["reason"] = written.Reason;
        }

        return answer;
    }

    /// <summary>
    ///  The most a file sent to a serial port may hold: 1 MiB, at ten bits a character (8N1) about nine minutes of a line at
    ///  19200 baud and nearly five hours at 600.
    /// </summary>
    internal const int MaximumSendFile = 1 << 20;

    // A serial port's send: text, typed or pasted, whose line endings go as CR, as a terminal's RETURN sends; or a
    // file at path, as its bytes, or with asText as text. Characters past $FF have no byte and are left out and
    // counted. The answer says how many went into the queue, how many were left out, and how many wait.
    private static JsonObject Send(OutputDevice device, ISerialInput input, JsonObject args)
    {
        if (input.Refusal is { } refusal) { throw new InvalidOperationException(refusal); }

        byte[] bytes;
        int skipped = 0;
        if (args.String("path") is { } path)
        {
            string full = Path.GetFullPath(path);
            long length = new FileInfo(full).Length;
            if (length > MaximumSendFile)
            {
                throw new ArgumentException(
                    $"{Path.GetFileName(full)} is {length:N0} bytes; {device.Info.Name} takes files of up to {MaximumSendFile:N0}.");
            }

            bytes = File.ReadAllBytes(full);
            if (args.Bool("asText") == true)
            {
                bytes = SerialText(System.Text.Encoding.Latin1.GetString(bytes), out skipped);
            }
        }
        else
        {
            bytes = SerialText(args.String("text") ?? throw new ArgumentException("text or path is required."), out skipped);
        }

        input.Send(bytes);
        return new JsonObject { ["sent"] = bytes.Length, ["skipped"] = skipped, ["pending"] = input.Pending };
    }

    /// <summary>
    ///  Turns text into the bytes a serial line carries: CR LF, LF and CR each become one CR, and characters past
    ///  <c>$FF</c> are left out.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="skipped">How many characters were left out.</param>
    /// <returns>The bytes.</returns>
    internal static byte[] SerialText(string text, out int skipped)
    {
        byte[] bytes = new byte[text.Length];
        int count = 0;
        skipped = 0;
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (character == '\r' && index + 1 < text.Length && text[index + 1] == '\n') { index++; }
            if (character is '\r' or '\n')
            {
                bytes[count++] = 0x0D;
            }
            else if (character <= 0xFF)
            {
                bytes[count++] = (byte)character;
            }
            else
            {
                // A surrogate pair is one character.
                if (char.IsHighSurrogate(character) && index + 1 < text.Length && char.IsLowSurrogate(text[index + 1]))
                {
                    index++;
                }

                skipped++;
            }
        }

        return bytes[..count];
    }

    /// <summary>
    ///  Takes what each watched serial port sent since the last take, for <c>retro/serial</c>.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>Each port with bytes, and its bytes.</returns>
    internal static IEnumerable<(string Id, byte[] Bytes)> TakeWatched(IEnumerable<IDevice> devices)
    {
        foreach (OutputDevice device in devices.OfType<OutputDevice>())
        {
            if (device.TakeWatched() is { Length: > 0 } bytes) { yield return (device.Id, bytes); }
        }
    }

    /// <summary>
    ///  Writes what the machine's printers and serial ports hold to their files.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    internal static void FlushOutput(IEnumerable<IDevice> devices)
    {
        foreach (IDevice device in devices)
        {
            (device as OutputDevice)?.Flush();
        }
    }

    /// <summary>
    ///  Closes the files the machine's printers and serial ports send to, as the machine goes away.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>
    ///  What to tell the person: a file that could not take its bytes, and bytes that went to no file.
    /// </returns>
    internal static List<string> CloseOutput(IEnumerable<IDevice> devices)
    {
        List<string> said = [];
        foreach (OutputDevice device in devices.OfType<OutputDevice>())
        {
            string? label = device.Media?.Label;

            // A failure a frame's flush already met is the media's warning, and Detach lets that file go quietly.
            string? failed = device.Media?.Warning;
            try
            {
                device.Detach();
            }
            catch (IOException exception)
            {
                failed = exception.Message;
                device.Detach();
            }

            if (failed is not null) { said.Add($"{device.Info.Name}: {Path.GetFileName(label)}: {failed}"); }

            if (device.Held.Length != 0)
            {
                int held = device.Held.Length;
                said.Add($"{device.Info.Name}: {held} {(held == 1 ? "byte" : "bytes")} the machine sent went to no file.");
            }
        }

        return said;
    }

    // The format a file is named for, by its extension, such as TXT.
    private static string OutputFormat(string path)
    {
        string extension = Path.GetExtension(path).TrimStart('.');
        return extension.Length == 0 ? "RAW" : extension.ToUpperInvariant();
    }
}
