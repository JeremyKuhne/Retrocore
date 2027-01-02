// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal static partial class MediaActions
{
    [ThreadStatic]
    private static Action<string>? s_outputReplacementStaged;
    [ThreadStatic]
    private static Action<string>? s_outputReplacementPublished;
    [ThreadStatic]
    private static Action<string, string>? s_outputReplacementPublishing;
    [ThreadStatic]
    private static Action<string>? s_outputBackupDeleting;

    // A printer's or serial port's file: record sends what is held, and from then on what the machine sends, to the
    // file at path, replacing it, as recording a tape does; eject closes it, and what comes after is held.
    // nextPage moves a dot matrix printer's paper to the start of the next page. The answer has no outcome, so the machine's own DeviceAction is not asked.
    private static JsonObject Output(
        OutputDevice device,
        string action,
        JsonObject args,
        IReadOnlyList<IDevice>? devices)
    {
        switch (action)
        {
            case "record":
                string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                string target = ImageWriter.Resolve(path);

                OutputDevice? owner = null;
                if (devices is not null)
                {
                    foreach (OutputDevice other in devices.OfType<OutputDevice>())
                    {
                        if (ReferenceEquals(other, device)) { continue; }
                        if (other.Media is not { } media) { continue; }
                        if (!SameOutputFile(path, media.Label)) { continue; }
                        owner = other;
                        break;
                    }
                }

                if (owner is not null)
                {
                    throw new InvalidOperationException(
                        $"{owner.Info.Name} already sends to {path}. Choose a different file.");
                }

                if (device.Media is { } current)
                {
                    if (SameOutputFile(path, current.Label))
                    {
                        throw new InvalidOperationException($"{device.Info.Name} already sends to {path}. Choose a different file.");
                    }

                    if (current.Warning is null)
                    {
                        // Report a new write failure before touching the destination, without detaching on an open
                        // failure.
                        device.Finish();
                        if (device.Media?.Warning is { } failure) { throw new IOException(failure); }
                    }
                }

                string folder = Path.GetDirectoryName(target) ?? throw new ArgumentException($"{target} is not a file.");
                string temporary = Path.Join(folder, $".{Path.GetFileName(target)}.{Guid.NewGuid():N}.output");
                string? backup = null;
                FileStream? file = null;
                try
                {
                    // Refuse an overlapping publication even if it would replace the file with identical bytes.
                    using FileStream held = ImageWriter.Lock(target, wait: false);
                    FileRevision? expected = FileRevision.Read(target);
                    UnixFileMode? originalMode = !OperatingSystem.IsWindows() && expected is not null
                        ? File.GetUnixFileMode(target)
                        : null;

                    file = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.Read | FileShare.Delete);
                    if (originalMode is { } mode) { File.SetUnixFileMode(temporary, mode); }
                    byte[] contents = device.TakeContents(OutputFormat(path));
                    file.Write(contents);
                    file.Flush(flushToDisk: true);
                    OutputReplacementStaged?.Invoke(temporary);
                    FileRevision? currentRevision = FileRevision.Read(target);
                    bool unchanged = expected is null ? currentRevision is null : expected.SameAs(currentRevision);
                    if (!unchanged)
                    {
                        throw new IOException(
                            $"{Path.GetFileName(path)} changed after recording to it was requested; the replacement was not written.");
                    }

                    if (currentRevision is not null)
                    {
                        backup = $".{Path.GetFileName(target)}.{Guid.NewGuid():N}.output-backup";
                        backup = Path.Join(folder, backup);
                        file.Dispose();
                        file = null;
                        if (OperatingSystem.IsWindows())
                        {
                            File.Replace(temporary, target, backup, ignoreMetadataErrors: true);
                        }
                        else
                        {
                            CopyForBackup(target, backup);
                            OutputReplacementPublishing?.Invoke(target, backup);
                            try
                            {
                                File.Move(temporary, target, overwrite: true);
                            }
                            catch (Exception installation) when (
                                installation is IOException or UnauthorizedAccessException)
                            {
                                try
                                {
                                    File.Delete(backup);
                                }
                                catch (Exception cleanup) when (
                                    cleanup is IOException or UnauthorizedAccessException)
                                {
                                    string failure = $"The output replacement could not be installed: {installation.Message}. The original output remains at {target}; its backup remains at {backup}.";
                                    throw new IOException(
                                        failure,
                                        new AggregateException(installation, cleanup));
                                }

                                backup = null;
                                throw;
                            }
                        }
                    }
                    else
                    {
                        File.Move(temporary, target);
                    }

                    Stream output;
                    try
                    {
                        OutputReplacementPublished?.Invoke(target);
                        file?.Dispose();
                        file = null;
                        if (device.Job?.IsRewritten(OutputFormat(path)) == true)
                        {
                            output = new RewrittenFile(target, FileRevision.Of(target, contents));
                        }
                        else
                        {
                            file = new(target, FileMode.Open, FileAccess.Write, FileShare.Read);
                            file.Seek(0, SeekOrigin.End);
                            output = file;
                        }
                    }
                    catch (Exception publication)
                    {
                        if (backup is not null)
                        {
                            try
                            {
                                if (OperatingSystem.IsWindows())
                                {
                                    File.Replace(
                                        backup,
                                        target,
                                        destinationBackupFileName: null,
                                        ignoreMetadataErrors: true);
                                }
                                else
                                {
                                    File.Move(backup, target, overwrite: true);
                                }

                                backup = null;
                            }
                            catch (Exception rollback) when (rollback is IOException or UnauthorizedAccessException)
                            {
                                string failure = $"The output replacement could not be reopened or rolled back: {publication.Message}; rollback failed: {rollback.Message}. The original output remains at {backup}.";
                                throw new IOException(
                                    failure,
                                    new AggregateException(publication, rollback));
                            }
                        }
                        else if (expected is null)
                        {
                            File.Delete(target);
                        }

                        throw;
                    }

                    try
                    {
                        device.Detach();
                    }
                    catch (IOException exception)
                    {
                        // The new file has all of a printer's pages, or gets them. The old one lacks its last sheet.
                        device.Notice($"{Path.GetFileName(device.Media?.Label)}: {exception.Message}");
                        device.Detach();
                    }

                    device.AttachStaged(output, path, OutputFormat(path), contents.Length);
                    file = null;
                    if (backup is not null)
                    {
                        try
                        {
                            OutputBackupDeleting?.Invoke(backup);
                            File.Delete(backup);
                        }
                        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                        {
                            device.Notice($"The output was attached, but its backup could not be removed ({exception.Message.TrimEnd('.')}). The original remains at {backup}.");
                        }
                    }
                }
                finally
                {
                    file?.Dispose();
                    File.Delete(temporary);
                    // A backup left here is the only recoverable original. A successful binding or rollback removes it
                    // above; do not turn a failed rollback into data loss.
                }

                // A page that isn't full has not come out yet, and a file without it can look empty, as if the save had
                // failed. What is printed on it later replaces it. This waits for the lock above to be let go, as a Word
                // document takes it again.
                device.Finish();
                break;
            case "eject":
                if (device.Detach()) { device.Job?.End(); }
                break;
            case "nextPage" when device.Job is { } job:
                job.StartNextPage();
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

    private static bool SameOutputFile(string path, string own)
    {
        if (SameFile(path, own)) { return true; }
        try
        {
            return SameFile(ImageWriter.ResolveFully(path), ImageWriter.ResolveFully(own));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Gets or sets what is called after a replacement output is staged and before it is published, for tests.
    /// </summary>
    internal static Action<string>? OutputReplacementStaged
    {
        get => s_outputReplacementStaged;
        set => s_outputReplacementStaged = value;
    }

    /// <summary>
    ///  Gets or sets what is called after an output replacement is published and before it is attached, for tests.
    /// </summary>
    internal static Action<string>? OutputReplacementPublished
    {
        get => s_outputReplacementPublished;
        set => s_outputReplacementPublished = value;
    }

    /// <summary>
    ///  Gets or sets what is called after a recoverable backup exists and before existing output is published.
    /// </summary>
    internal static Action<string, string>? OutputReplacementPublishing
    {
        get => s_outputReplacementPublishing;
        set => s_outputReplacementPublishing = value;
    }

    /// <summary>
    ///  Gets or sets what is called before a committed output backup is removed, for tests.
    /// </summary>
    internal static Action<string>? OutputBackupDeleting
    {
        get => s_outputBackupDeleting;
        set => s_outputBackupDeleting = value;
    }

    /// <summary>
    ///  The most a file sent to a serial port may hold: 1 MiB, at ten bits a character (8N1) about nine minutes of a
    ///  line at 19200 baud and nearly five hours at 600.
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
    ///  Finalizes printer and serial output before the window decides to close. Files are detached only when every
    ///  output is writable, so a failure leaves each binding and held bytes available for another attempt.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>Concrete warnings that require acknowledgement before close.</returns>
    internal static List<string> PrepareCloseOutput(IEnumerable<IDevice> devices)
    {
        List<OutputDevice> outputs = [.. devices.OfType<OutputDevice>()];
        foreach (OutputDevice output in outputs) { output.Finish(); }

        List<string> notes = [];
        foreach (OutputDevice output in outputs)
        {
            if (output.Media is { Warning: { } warning } media)
            {
                string file = Path.GetFileName(media.Label);
                notes.Add(
                    $"The machine's output could not be finalized before close: {output.Info.Name} ({file}): {warning}");
            }
            else if (output.Media is null && output.Held.Length != 0)
            {
                int held = output.Held.Length;
                string amount = $"{held} {(held == 1 ? "byte" : "bytes")}";
                notes.Add(
                    $"The machine's output could not be finalized before close: {output.Info.Name} has {amount}{HeldWithNoFile}");
            }
        }

        return notes;
    }

    /// <summary>
    ///  Takes non-failing output cleanup notices for the existing user-visible notification path.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>The cleanup notices to show.</returns>
    internal static List<string> TakeOutputNotices(IEnumerable<IDevice> devices)
    {
        List<string> notices = [];
        foreach (OutputDevice device in devices.OfType<OutputDevice>())
        {
            if (device.TakeNotice() is { } notice) { notices.Add(notice); }
        }

        return notices;
    }

    /// <summary>
    ///  Detaches printer and serial output after all close preflight has succeeded.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>Any concrete write failure encountered while detaching.</returns>
    internal static List<string> CommitCloseOutput(IEnumerable<IDevice> devices) => CloseOutput(devices);

    /// <summary>
    ///  How the note of bytes held for no file before a machine is closed ends.
    /// </summary>
    internal const string HeldWithNoFile = " held with no file.";

    /// <summary>
    ///  How the note of bytes held for no file as a machine goes away ends, which loses nothing the person asked for.
    /// </summary>
    internal const string WentToNoFile = " the machine sent went to no file.";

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

            // A failure a frame's flush already met is the media's warning, and Detach lets that file go quietly, unless
            // its last try writes everything.
            string? warning = device.Media?.Warning;
            string? failed = null;
            try
            {
                if (!device.Detach()) { failed = warning; }
            }
            catch (IOException exception)
            {
                // One that is written again as a whole gets another try.
                failed = device.Detach() ? null : exception.Message;
            }

            if (failed is not null) { said.Add($"{device.Info.Name}: {Path.GetFileName(label)}: {failed}"); }

            if (device.Held.Length != 0)
            {
                int held = device.Held.Length;
                said.Add($"{device.Info.Name}: {held} {(held == 1 ? "byte" : "bytes")}{WentToNoFile}");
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

    private static void CopyForBackup(string source, string destination)
    {
        File.Copy(source, destination);
        using FileStream copy = new(destination, FileMode.Open, FileAccess.Write, FileShare.None);
        copy.Flush(flushToDisk: true);
    }
}
