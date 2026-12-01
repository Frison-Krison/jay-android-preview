using Amber.Core.Launch;
using Amber.Core.Multiplayer.Public;
using System.Globalization;
using System.Security.Cryptography;

if (args is ["initialize", var publicPath])
{
    var channel = TrustSigner.Generate(out var seed);
    File.WriteAllText(publicPath, Convert.ToBase64String(channel.PublicKey));
    // The caller pipes standard output directly to the repository's secret store.
    Console.Write(Convert.ToBase64String(seed));
    CryptographicOperations.ZeroMemory(seed);
    return;
}
if (args is not [var tag, var codeText, var commit, var sums, var output, var pub])
    throw new ArgumentException("Expected tag, Android build, source commit, checksums, output, and public key file.");
var code = int.Parse(codeText, CultureInfo.InvariantCulture);
var version = Version.Parse(tag.TrimStart('v'));
if (version.Revision != code || code <= 0 || tag != $"v{version}")
    throw new ArgumentException("Release tag and APK build disagree.");
var signer = TrustSigner.FromSeed(Environment.GetEnvironmentVariable("PREVIEW_METADATA_SEED")!);
if (Convert.ToBase64String(signer.PublicKey) != File.ReadAllText(pub).Trim())
    throw new InvalidDataException("Incorrect preview metadata signer.");
var trust = new TrustList([signer.PublicKey], 1);
var hash = Convert.ToHexStringLower(SHA256.HashData(File.ReadAllBytes(sums)));
var statement = new ReleaseStatement(tag, code, commit, hash, trust.Hash, ReleaseStatement.NoLog);
if (!statement.IsValid) throw new InvalidDataException("Invalid release metadata.");
var signatures = ReleaseSignature.Cosign(ReleaseSignature.Create(statement), signer);
if (!ReleaseSignature.Verify(signatures, File.ReadAllBytes(sums), null, tag, trust).IsValid)
    throw new InvalidDataException("Self-verification failed.");
File.WriteAllText(output, signatures);
