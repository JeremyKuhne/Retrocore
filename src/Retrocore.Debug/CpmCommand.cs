// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Debug;

/// <summary>
///  Lists, copies out, adds and deletes the files on a CP/M disk image: a SoftCard's, a Kaypro II's or 4's, an
///  Altair's, a standard 8-inch one or a TRS-80 Model 4's (<see cref="CpmVolume"/>).
/// </summary>
/// <remarks>
///  <para>
///   <c>--cpm files disk [--json]</c> lists every user's files. <c>--cpm extract disk NAME output [--text]</c> writes
///   one, whole records as CP/M keeps them, or with <c>--text</c> as plain text, to its <c>$1A</c> and with line feeds
///   alone. <c>--cpm add disk file [NAME] [--text] [--overwrite]</c> adds a host file under its own name or another,
///   with <c>--text</c> its lines ended as CP/M's are, with CR and LF. <c>--cpm delete disk NAME</c> deletes one. A
///   file of a user other than 0 is <c>3:NAME.TYP</c>. A change that fails leaves the image as it was.
///  </para>
/// </remarks>
internal static class CpmCommand
{
    private const string Usage = "Usage: --cpm files disk [--json] | --cpm extract disk NAME output [--text]"
        + " | --cpm add disk file [NAME] [--text] [--overwrite] | --cpm delete disk NAME";

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--cpm</c>.</param>
    /// <returns>The process exit code.</returns>
    internal static int Run(string[] args)
    {
        // The options may stand anywhere; anything else that starts with two dashes is a mistake, not a file.
        string[] operands = [.. args.Where(argument => !argument.StartsWith("--", StringComparison.Ordinal))];
        HashSet<string> options = [with(StringComparer.Ordinal), .. args.Except(operands)];
        bool Only(params ReadOnlySpan<string> allowed)
        {
            foreach (string option in options)
            {
                if (!allowed.Contains(option)) { return false; }
            }

            return true;
        }

        try
        {
            return operands switch
            {
                ["files", string disk] when Only("--json") => List(disk, options.Contains("--json")),
                ["extract", string disk, string name, string output] when Only("--text") => Extract(disk, name, output, options.Contains("--text")),
                ["add", string disk, string file, .. string[] name] when name.Length < 2 && Only("--text", "--overwrite") =>
                    Add(disk, file, name.Length == 0 ? Path.GetFileName(file) : name[0], options.Contains("--text"), options.Contains("--overwrite")),
                ["delete", string disk, string name] when Only() => Delete(disk, name),
                _ => Fail(Usage, code: 2)
            };
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidDataException
            or InvalidOperationException
            or IOException
            or NotSupportedException
            or UnauthorizedAccessException)
        {
            return Fail(exception.Message);
        }
    }

    private static CpmVolume Read(string disk) => CpmVolume.Read(KryoFluxImage.ReadFile(disk), Path.GetExtension(disk));

    private static int List(string disk, bool json)
    {
        CpmVolume volume = Read(disk);
        JsonArray entries = [];
        foreach (MediaFile file in volume.List())
        {
            if (json)
            {
                entries.Add((JsonNode)new JsonObject
                {
                    ["name"] = file.Name,
                    ["path"] = file.Path,
                    ["type"] = file.Type,
                    ["locked"] = file.Locked,
                    ["length"] = file.Length,
                    ["blocks"] = file.Sectors
                });

                continue;
            }

            Console.WriteLine($"{(file.Locked ? '*' : ' ')}{file.Path,-15} {file.Length,7} bytes");
        }

        Console.WriteLine(json ? entries.ToJsonString() : $"{volume.Machine} CP/M disk, {volume.FreeBytes / 1024}K free");
        return 0;
    }

    private static int Extract(string disk, string name, string output, bool text)
    {
        byte[] bytes = Read(disk).Read(name);
        if (text)
        {
            int end = Array.IndexOf(bytes, (byte)0x1A);
            string plain = Encoding.Latin1.GetString(bytes, 0, end < 0 ? bytes.Length : end);
            File.WriteAllText(output, LineFeeds(plain));
        }
        else
        {
            File.WriteAllBytes(output, bytes);
        }

        Console.WriteLine($"Wrote {name.ToUpperInvariant()}, {(text ? "as text" : $"{bytes.Length} bytes")}, to {output}.");
        return 0;
    }

    private static int Add(string disk, string file, string name, bool text, bool overwrite)
    {
        byte[] bytes = text ? Text(file) : File.ReadAllBytes(file);
        AtomicFile.WriteAllBytes(disk, Read(disk).Inject(name, bytes, overwrite));
        Console.WriteLine($"Added {name.ToUpperInvariant()}, {bytes.Length} bytes.");
        return 0;
    }

    private static int Delete(string disk, string name)
    {
        AtomicFile.WriteAllBytes(disk, Read(disk).Delete(name));
        Console.WriteLine($"Deleted {name.ToUpperInvariant()}.");
        return 0;
    }

    // A host text file as CP/M's: a byte to a character, each line ended with CR and LF.
    private static byte[] Text(string file)
    {
        string text = LineFeeds(File.ReadAllText(file)).Replace("\n", "\r\n", StringComparison.Ordinal);
        foreach (Rune character in text.EnumerateRunes())
        {
            if (character == Rune.ReplacementChar)
            {
                throw new InvalidDataException($"{file} is not UTF-8 text; add it without --text, or convert it first.");
            }

            if (character.Value > 0xFF)
            {
                throw new InvalidDataException(
                    $"{file} has a character that is not one byte, '{character}' (U+{character.Value:X4}), which CP/M's text cannot hold.");
            }
        }

        return Encoding.Latin1.GetBytes(text);
    }

    // CR LF and CR as LF. String.ReplaceLineEndings would take a form feed, a listing's page break, for one too.
    private static string LineFeeds(string text) =>
        text.Replace("\r\n", "\n", StringComparison.Ordinal).Replace('\r', '\n');

    private static int Fail(string message, int code = 1)
    {
        Console.Error.WriteLine(message);
        return code;
    }
}
