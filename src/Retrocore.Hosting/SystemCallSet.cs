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
/// <param name="call">
///  Finds the number that names a call from any that makes it, or null when the number can't be a call. Null when each
///  call has one number.
/// </param>
/// <param name="otherNames">The second names that some calls have, with their numbers, or null for none.</param>
internal sealed class SystemCallSet(
    string id,
    string title,
    string example,
    int digits,
    bool takesAnyNumber,
    IReadOnlyDictionary<int, string> names,
    Func<int, int?>? call = null,
    IReadOnlyDictionary<string, int>? otherNames = null)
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
    ///  Finds a call's name.
    /// </summary>
    /// <param name="number">The call's number.</param>
    /// <returns>The name, or null when it has none.</returns>
    public string? Name(int number) => Call(number) is { } known ? names.GetValueOrDefault(known) : null;

    /// <summary>
    ///  Says whether two numbers make the same call, as Macintosh trap words with different flags do.
    /// </summary>
    /// <param name="first">The first number.</param>
    /// <param name="second">The second number.</param>
    /// <returns>Whether they do.</returns>
    public bool Same(int first, int second) => first == second || (Call(first) is { } known && known == Call(second));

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
            return Call(number) is not null && (takesAnyNumber || Name(number) is not null) ? number : null;
        }

        string wanted = Letters(item);
        IEnumerable<(string Name, int Number)> all =
        [
            .. names.Select(known => (known.Value, known.Key)),
            .. (otherNames ?? new Dictionary<string, int>()).Select(other => (other.Key, other.Value))
        ];

        foreach ((string name, int known) in all)
        {
            if (Letters(name).Equals(wanted, StringComparison.OrdinalIgnoreCase)) { return known; }
        }

        return null;

        static string Letters(string name) => name.Replace(" ", "").Replace("_", "").Replace(".", "");
    }

    private int? Call(int number) => call is null ? number : call(number);
}
