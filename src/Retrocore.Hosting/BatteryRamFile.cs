// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A launch's file that keeps a machine's battery-backed RAM between sessions, as its battery does.
/// </summary>
/// <param name="path">The file's full path.</param>
internal sealed class BatteryRamFile(string path)
{
    private byte[]? _saved;

    /// <summary>
    ///  Gets the file's full path.
    /// </summary>
    internal string Path => path;

    /// <summary>
    ///  Fills the RAM from the file, when it exists.
    /// </summary>
    /// <param name="ram">The RAM.</param>
    /// <param name="file">What the file is, for the message when it is of another size.</param>
    /// <param name="what">What the RAM is, for that message.</param>
    /// <returns>Whether the file was there.</returns>
    /// <exception cref="ArgumentException">The file is not the RAM's size.</exception>
    internal bool Load(Span<byte> ram, string file, string what)
    {
        if (!File.Exists(path)) { return false; }
        byte[] saved = File.ReadAllBytes(path);
        if (saved.Length != ram.Length)
        {
            throw new ArgumentException($"The {file} {path} has {saved.Length} bytes; {what} has {ram.Length}.");
        }

        saved.CopyTo(ram);
        return true;
    }

    /// <summary>
    ///  Takes the RAM as it is now for what the file holds, so <see cref="Save"/> with <c>onlyChanged</c> waits for
    ///  a change.
    /// </summary>
    /// <param name="ram">The RAM.</param>
    internal void MarkSaved(ReadOnlySpan<byte> ram) => _saved = ram.ToArray();

    /// <summary>
    ///  Writes the RAM to a file beside the kept one, then over it, so a save that fails leaves the file as it was.
    /// </summary>
    /// <param name="ram">The RAM.</param>
    /// <param name="onlyChanged">Whether to write only a RAM that differs from the last one written.</param>
    internal void Save(ReadOnlySpan<byte> ram, bool onlyChanged)
    {
        if (onlyChanged && _saved is not null && ram.SequenceEqual(_saved)) { return; }
        byte[] bytes = ram.ToArray();
        string temporary = $"{path}.{Environment.ProcessId}.tmp";
        try
        {
            File.WriteAllBytes(temporary, bytes);
            File.Move(temporary, path, overwrite: true);
            _saved = bytes;
        }
        finally
        {
            if (File.Exists(temporary)) { File.Delete(temporary); }
        }
    }
}
