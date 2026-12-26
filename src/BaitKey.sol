// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title BaitKey
/// @notice Turns a public seed into a secp256k1 public key without ever creating a private key.
/// @dev Try-and-increment: hash the seed to an x coordinate and keep the first one that lies on the
///      curve. A hash picks the point, so no private scalar is involved at any step.
library BaitKey {
    /// @dev secp256k1 field prime.
    uint256 internal constant P =
        0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F;

    /// @dev (P + 1) / 4. Raising to this power gives a square root because P = 3 mod 4.
    uint256 private constant SQRT_EXPONENT =
        0x3FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFBFFFFF0C;

    bytes32 internal constant DOMAIN = keccak256("SourceMint.Bait.v1");

    error ModExpFailed();

    function derive(bytes32 seed) internal view returns (uint256 counter, uint256 x, uint256 y) {
        for (;; ++counter) {
            x = uint256(keccak256(abi.encode(DOMAIN, seed, counter)));
            if (x >= P) continue;

            uint256 rhs = addmod(mulmod(mulmod(x, x, P), x, P), 7, P);
            y = _modExp(rhs, SQRT_EXPONENT);
            if (mulmod(y, y, P) != rhs) continue;

            if (y & 1 == 1) y = P - y;
            return (counter, x, y);
        }
    }

    function toAddress(uint256 x, uint256 y) internal pure returns (address) {
        return address(uint160(uint256(keccak256(abi.encode(x, y)))));
    }

    /// @dev base ** exponent % P through the modexp precompile.
    function _modExp(uint256 base, uint256 exponent) private view returns (uint256) {
        (bool ok, bytes memory out) = address(0x05)
            .staticcall(abi.encode(uint256(32), uint256(32), uint256(32), base, exponent, P));
        if (!ok || out.length != 32) revert ModExpFailed();
        return abi.decode(out, (uint256));
    }
}
