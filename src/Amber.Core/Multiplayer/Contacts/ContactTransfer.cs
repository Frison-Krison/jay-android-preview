using Amber.Core.Multiplayer.Transport;

namespace Amber.Core.Multiplayer.Contacts;

/// <summary>A contact-handshake envelope that players can deliver through their own chat.</summary>
public static class ContactTransfer
{
    public const string Prefix = "JAYF1-";

    public static string Encode(X25519KeyPair sender, MailMessage message)
    {
        if (!message.IsContactExchange) throw new ArgumentException("Expected a contact exchange.", nameof(message));
        return Prefix + Convert.ToBase64String(SealedMail.Seal(sender, message.To, message));
    }

    public static (byte[] Sender, MailMessage Message)? Open(X25519KeyPair recipient, string text)
    {
        if (!text.StartsWith(Prefix, StringComparison.Ordinal) ||
            text.Length - Prefix.Length > (SealedMail.MaxBlob + 2) / 3 * 4) return null;
        var buffer = new byte[SealedMail.MaxBlob];
        if (!Convert.TryFromBase64Chars(text.AsSpan(Prefix.Length), buffer, out var length)) return null;
        var opened = SealedMail.Open(recipient, buffer.AsSpan(0, length));
        return opened is { Message.IsContactExchange: true } ? opened : null;
    }
}
