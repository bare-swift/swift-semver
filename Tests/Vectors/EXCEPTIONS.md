# Test-parity exceptions

Per [RFC-0002](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0002-test-parity-policy.md), this file records how the tests differ from upstream.

## Source: `semver` (Rust crate, dtolnay/semver)

`tests/test_version.rs`, `tests/test_version_req.rs` and `tests/test_identifier.rs` are ported case by case, with the same names converted to camelCase. Every error message is checked byte for byte against the upstream `Display` output.

Not ported:
- **`test_align`.** It checks `format!("{:20}")` width and fill padding, which is a Rust `fmt` feature that Swift's `description` doesn't have.
- **`test_node_semver` cfg.** This is an alternate test mode that checks the crate against node-semver. Only the default (Cargo semantics) mode is ported.
- **Identifier small-string representation.** `test_identifier::test_new` exercises the crate's inline and heap storage boundary. The behavior it checks (equality, length, round-trip for lengths 0 to 280 and a 5.6M-character identifier) is ported, but the storage detail has no Swift equivalent.

Added: `cmpPrecedenceDocExample` and `buildMetadataOrder`, taken from upstream doc comments.
