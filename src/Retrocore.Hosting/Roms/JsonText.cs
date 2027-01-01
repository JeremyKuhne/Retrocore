// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Changes the text of a JSON file without touching the rest of it, so that its comments and layout stay.
/// </summary>
internal static class JsonText
{
    // People read and edit the file, so accented letters and apostrophes stay as they are.
    private static readonly JsonSerializerOptions s_plain = new()
    {
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping
    };

    /// <summary>
    ///  Sets an object's text property.
    /// </summary>
    /// <param name="json">The file's text.</param>
    /// <param name="path">The names of the properties that lead to the object.</param>
    /// <param name="name">The property's name.</param>
    /// <param name="value">Its value.</param>
    /// <param name="after">The property it goes after when it isn't there yet.</param>
    /// <returns>The changed text.</returns>
    /// <exception cref="InvalidDataException">There is no such object, or it has neither property.</exception>
    internal static string Set(string json, IReadOnlyList<string> path, string name, string value, string after)
    {
        byte[] bytes = Encoding.UTF8.GetBytes(json);
        JsonReaderOptions options = new() { AllowTrailingCommas = true, CommentHandling = JsonCommentHandling.Skip };
        Utf8JsonReader reader = new(bytes, options);
        string written = JsonValue.Create(value).ToJsonString(s_plain);
        (int Key, int End)? beside = null;
        int found = 0;
        reader.Read();
        while (reader.Read() && reader.TokenType == JsonTokenType.PropertyName)
        {
            string? key = reader.GetString();
            int start = (int)reader.TokenStartIndex;
            reader.Read();
            if (found < path.Count)
            {
                // Into the next object of the path, or past any other value.
                if (key == path[found] && reader.TokenType == JsonTokenType.StartObject) { found++; }
                else { reader.Skip(); }
                continue;
            }

            int from = (int)reader.TokenStartIndex;
            reader.Skip();
            int end = (int)reader.BytesConsumed;
            if (key == name) { return Join(bytes[..from], written, bytes[end..]); }
            if (key == after) { beside = (start, end); }
        }

        if (beside is not { } place)
        {
            throw new InvalidDataException($"There is no '{after}' at {string.Join(".", path)}.");
        }

        // On a line of its own, as far in as the one before, when that one is.
        int space = place.Key;
        while (space > 0 && bytes[space - 1] is (byte)' ' or (byte)'\t' or (byte)'\r' or (byte)'\n') { space--; }
        string gap = Encoding.UTF8.GetString(bytes[space..place.Key]);
        if (!gap.Contains('\n', StringComparison.Ordinal)) { gap = " "; }
        return Join(bytes[..place.End], $",{gap}\"{name}\": {written}", bytes[place.End..]);
    }

    private static string Join(ReadOnlySpan<byte> before, string text, ReadOnlySpan<byte> after) =>
        $"{Encoding.UTF8.GetString(before)}{text}{Encoding.UTF8.GetString(after)}";
}
