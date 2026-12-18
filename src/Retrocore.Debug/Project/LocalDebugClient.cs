// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Globalization;
using System.IO.Pipes;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Touki;

namespace Retrocore.Debug.Project;

/// <summary>
///  A debug client in the host's own process: it talks to a <see cref="DebugSession"/> over pipes, as an editor does
///  over the host's standard streams, so <c>retrocore test</c> drives a machine through the same requests.
/// </summary>
internal sealed class LocalDebugClient : DisposableBase
{
    private readonly AnonymousPipeServerStream _toHost = new(PipeDirection.Out);
    private readonly AnonymousPipeClientStream _hostInput;
    private readonly AnonymousPipeServerStream _fromHost = new(PipeDirection.In);
    private readonly AnonymousPipeClientStream _hostOutput;
    private readonly DebugSession _session = new();
    private readonly Thread _host;
    private readonly Thread _reader;
    private readonly BlockingCollection<JsonObject> _responses = [];
    private readonly BlockingCollection<JsonObject> _events = [];
    private readonly TextWriter _error;
    private int _sequence;

    /// <summary>
    ///  Starts a session and the thread that reads its messages.
    /// </summary>
    /// <param name="error">Where a failure to end the session cleanly is said.</param>
    internal LocalDebugClient(TextWriter error)
    {
        _error = error;
        _hostInput = new(PipeDirection.In, _toHost.ClientSafePipeHandle);
        _hostOutput = new(PipeDirection.Out, _fromHost.ClientSafePipeHandle);
        DapTransport transport = new(_hostInput, _hostOutput);
        _session.Register(transport, transport.Stop);
        _host = new(() => transport.Run(End)) { IsBackground = true, Name = "retrocore test host" };
        _reader = new(Read) { IsBackground = true, Name = "retrocore test reader" };
        _host.Start();
        _reader.Start();
    }

    /// <summary>
    ///  Sends a request and waits for its response.
    /// </summary>
    /// <param name="command">The request's command, such as <c>launch</c>.</param>
    /// <param name="arguments">Its arguments.</param>
    /// <param name="wait">How long to wait for the response.</param>
    /// <param name="failure">The response's message when it failed, else null.</param>
    /// <returns>The response's body, or an empty object when it has none; null when it failed.</returns>
    /// <exception cref="TimeoutException">No response came in time.</exception>
    internal JsonObject? Request(string command, JsonObject arguments, TimeSpan wait, out string? failure)
    {
        int sequence = Interlocked.Increment(ref _sequence);
        byte[] json = Encoding.UTF8.GetBytes(new JsonObject
        {
            ["seq"] = sequence,
            ["type"] = "request",
            ["command"] = command,
            ["arguments"] = arguments
        }.ToJsonString());

        _toHost.Write(Encoding.ASCII.GetBytes($"Content-Length: {json.Length}\r\n\r\n"));
        _toHost.Write(json);
        _toHost.Flush();
        DateTime end = DateTime.UtcNow + wait;
        while (_responses.TryTake(out JsonObject? response, Remaining(end)))
        {
            // A response to an earlier request that timed out is passed over.
            if (response.Int("request_seq") != sequence) { continue; }
            bool succeeded = response.Bool("success") == true;
            failure = succeeded ? null : response.String("message") ?? $"{command} failed.";
            return succeeded ? response["body"] as JsonObject ?? [] : null;
        }

        throw new TimeoutException($"{command} had no response in {wait.TotalSeconds:0} seconds.");
    }

    /// <summary>
    ///  Waits for the next event with a name that a test accepts, passing over the rest.
    /// </summary>
    /// <param name="name">The event, such as <c>retro/run/result</c>.</param>
    /// <param name="accept">Whether an event's body is the one waited for.</param>
    /// <param name="wait">How long to wait.</param>
    /// <returns>The event's body.</returns>
    /// <exception cref="TimeoutException">No such event came in time.</exception>
    internal JsonObject Event(string name, Func<JsonObject, bool> accept, TimeSpan wait)
    {
        DateTime end = DateTime.UtcNow + wait;
        while (_events.TryTake(out JsonObject? message, Remaining(end)))
        {
            if (message.String("event") == name && message["body"] is JsonObject body && accept(body)) { return body; }
        }

        throw new TimeoutException(string.Create(CultureInfo.InvariantCulture, $"No {name} event came in {wait.TotalSeconds:0} seconds."));
    }

    // Ends the session, which saves what a machine keeps in a file of its own; a failure to save is said, as the host's
    // own Program does, rather than ending the process from the host's thread.
    private void End()
    {
        try
        {
            _session.End();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _error.WriteLine($"The session could not end cleanly: {exception.Message}");
        }
    }

    private static TimeSpan Remaining(DateTime end)
    {
        TimeSpan left = end - DateTime.UtcNow;
        return left > TimeSpan.Zero ? left : TimeSpan.Zero;
    }

    private void Read()
    {
        try
        {
            while (ReadMessage() is { } message)
            {
                (message.String("type") == "response" ? _responses : _events).Add(message);
            }
        }
        catch (Exception exception)
            when (exception is IOException or ObjectDisposedException or JsonException or FormatException or OverflowException or InvalidOperationException)
        {
            // The host has gone, the client is closing, or a message could not be read: either way nothing more comes,
            // and a request waiting for its response times out.
        }
    }

    // One message: its Content-Length header, then its JSON body; null at the end of the output.
    private JsonObject? ReadMessage()
    {
        List<byte> header = [];
        while (header.Count < 4 || !header[^4..].SequenceEqual("\r\n\r\n"u8.ToArray()))
        {
            int next = _fromHost.ReadByte();
            if (next < 0) { return null; }
            header.Add((byte)next);
        }

        const string Prefix = "Content-Length: ";
        string[] lines = Encoding.ASCII.GetString([.. header]).Split("\r\n");
        string length = lines.Single(line => line.StartsWith(Prefix, StringComparison.Ordinal))[Prefix.Length..];
        byte[] body = new byte[int.Parse(length, CultureInfo.InvariantCulture)];
        _fromHost.ReadExactly(body);
        return JsonNode.Parse(body) as JsonObject;
    }

    /// <summary>
    ///  Closes the session's input, which ends its transport, then ends the session, which stops a running machine,
    ///  before closing its output, so nothing writes an event to a closed pipe.
    /// </summary>
    /// <param name="disposing">Whether it is disposing rather than finalizing.</param>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _toHost.Dispose();
        _host.Join(TimeSpan.FromSeconds(30));
        try
        {
            End();
        }
        finally
        {
            _hostOutput.Dispose();
            _reader.Join(TimeSpan.FromSeconds(30));
        }

        _hostInput.Dispose();
        _fromHost.Dispose();
        _responses.Dispose();
        _events.Dispose();
    }
}
