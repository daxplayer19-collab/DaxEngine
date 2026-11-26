// DaxEngineSMB: opt-in SMB2/3 byte source for DaxEngine.
// Transport is kishikawakatsumi/SMBClient (pure-Swift, MIT, NWConnection-based),
// linked only by consumers that link the DaxEngineSMB product; it never
// enters the core engine binary.

/// Marker for the DaxEngineSMB module version surface.
public enum DaxEngineSMB {
    public static let isAvailable = true
}
