// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  The operating system calls a breakpoint or a log message can name on a machine, such as the Apple III's SOS calls.
/// </summary>
/// <param name="id">The word a breakpoint's name starts with, such as <c>sos</c>.</param>
/// <param name="title">The system's name, such as <c>SOS</c>.</param>
/// <param name="example">A call's name and a number, for messages.</param>
/// <param name="digits">The hexadecimal digits of a call's number.</param>
/// <param name="takesAnyNumber">Whether a number that has no name can still be a call.</param>
/// <param name="names">The calls' names by number.</param>
internal sealed class SystemCallSet(
    string id,
    string title,
    string example,
    int digits,
    bool takesAnyNumber,
    IReadOnlyDictionary<int, string> names)
{
    /// <summary>
    ///  Gets the word a breakpoint's name starts with, and a log message's placeholder, such as <c>sos</c>.
    /// </summary>
    public string Id => id;

    /// <summary>
    ///  Gets the system's name, such as <c>SOS</c>.
    /// </summary>
    public string Title => title;

    /// <summary>
    ///  Gets a call's name and a number, for messages.
    /// </summary>
    public string Example => example;

    /// <summary>
    ///  Gets the calls' names by number.
    /// </summary>
    public IReadOnlyDictionary<int, string> Names => names;

    /// <summary>
    ///  Writes a call's number, such as <c>$C8</c>.
    /// </summary>
    /// <param name="number">The number.</param>
    /// <returns>The text.</returns>
    public string Format(int number) => $"${number.ToString($"X{digits}", CultureInfo.InvariantCulture)}";

    /// <summary>
    ///  Reads a call by its name, such as <c>OPEN</c> or <c>get file info</c>, or its number, such as <c>$C8</c>.
    /// </summary>
    /// <param name="text">The name or number.</param>
    /// <returns>The call's number, or null when it names none.</returns>
    /// <remarks>
    ///  <para>
    ///   A name's case, spaces, underscores and full stops make no difference.
    ///  </para>
    /// </remarks>
    public int? Parse(string text)
    {
        string item = text.Trim();
        if (item.StartsWith('$')
            && int.TryParse(item.AsSpan(1), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int number)
            && number >> (digits * 4) == 0)
        {
            return takesAnyNumber || names.ContainsKey(number) ? number : null;
        }

        string wanted = Letters(item);
        foreach ((int call, string name) in names)
        {
            if (Letters(name).Equals(wanted, StringComparison.OrdinalIgnoreCase)) { return call; }
        }

        return null;

        static string Letters(string name) => name.Replace(" ", "").Replace("_", "").Replace(".", "");
    }
}
