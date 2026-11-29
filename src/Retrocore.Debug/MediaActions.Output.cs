// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal static partial class MediaActions
{
    // A printer's or serial port's file: record sends what is held, and from then on what the machine sends, to the
    // file at path, replacing it, as recording a tape does; eject closes it, and what comes after is held. The answer
    // has no outcome, so the machine's own DeviceAction is not asked.
    private static JsonObject Output(OutputDevice device, string action, JsonObject args)
    {
        switch (action)
        {
            case "record":
                string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                device.Detach();
                FileStream file = new(path, FileMode.Create, FileAccess.Write, FileShare.Read);
                try
                {
                    device.Attach(file, path, OutputFormat(path));
                }
                catch
                {
                    file.Dispose();
                    throw;
                }

                break;
            case "eject":
                device.Detach();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }

        return [];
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
