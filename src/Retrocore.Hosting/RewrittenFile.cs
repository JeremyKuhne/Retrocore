// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An output file that is replaced as a whole each time, such as a Word document: what is written goes into it with
///  <see cref="Flush"/>, all at once and only if no one else has changed it.
/// </summary>
/// <param name="path">The file.</param>
/// <param name="revision">What it is now.</param>
internal sealed class RewrittenFile(string path, FileRevision revision) : MemoryStream
{
    private FileRevision _revision = revision;

    /// <inheritdoc/>
    /// <exception cref="IOException">The file is as it was, and what was written to this stream is dropped.</exception>
    public override void Flush()
    {
        byte[] contents = ToArray();
        SetLength(0);
        if (contents.Length == 0)
        {
            return;
        }

        UnixFileMode? mode;
        ImageWrite write;
        try
        {
            mode = !OperatingSystem.IsWindows() && File.Exists(path) ? File.GetUnixFileMode(path) : null;
            write = ImageWriter.Write(path, contents, _revision);
        }
        catch (UnauthorizedAccessException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        _revision = write is { Outcome: "written", Revision: { } written }
            ? written
            : throw new IOException(write.Outcome == "conflict"
                ? "another program has changed it or taken it away"
                : "it can't be written to");

        if (!OperatingSystem.IsWindows() && mode is { } own)
        {
            try
            {
                File.SetUnixFileMode(path, own);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // The document is written, and has the mode of a new file.
            }
        }
    }
}
