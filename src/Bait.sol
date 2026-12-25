// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { ECDSA } from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import { EIP712 } from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import { BaitKey } from "./BaitKey.sol";

/// @title Bait
/// @notice 890,000 SRCMNT locked behind a secp256k1 key nobody has ever held.
///         If they move, somebody forged a signature. That is the alarm.
/// @dev No owner, no admin, no upgrade, no pause, no rescue. Tokens sent here are gone for good
///      unless claim() succeeds. Silence proves nothing: an attacker may prefer richer targets.
contract Bait is EIP712 {
    using SafeERC20 for IERC20;

    uint256 public constant BAIT_AMOUNT = 890_000 ether;
    bytes32 public constant CLAIM_TYPEHASH = keccak256("Claim(address recipient)");

    IERC20 public immutable token;

    /// @notice Bitcoin block whose hash seeds the key. Committed to before the block was mined.
    uint256 public immutable bitcoinHeight;
    /// @notice That block's hash, in the byte order block explorers print.
    bytes32 public immutable seed;

    uint256 public immutable keyCounter;
    uint256 public immutable keyX;
    uint256 public immutable keyY;
    address public immutable baitAddress;

    /// @notice When the bait was confirmed in place. Zero until arm() succeeds.
    uint256 public armedAt;
    /// @notice When the alarm tripped. Zero while the lock holds.
    uint256 public brokenAt;
    /// @notice Block of the claim, so anyone can find its transaction directly.
    uint256 public brokenAtBlock;

    event Armed(uint256 balance, uint256 timestamp);
    event QDay(address indexed recipient, uint256 amount, uint256 timestamp);

    error AlreadyArmed();
    error AlreadyBroken();
    error NotEnoughBait(uint256 balance);
    error BadRecipient();
    error WrongKey();

    constructor(IERC20 token_, uint256 bitcoinHeight_, bytes32 bitcoinBlockHash)
        EIP712("SourceMint Bait", "1")
    {
        token = token_;
        bitcoinHeight = bitcoinHeight_;
        seed = bitcoinBlockHash;
        (keyCounter, keyX, keyY) = _deriveKey(bitcoinBlockHash);
        baitAddress = BaitKey.toAddress(keyX, keyY);
    }

    /// @notice Start the clock. Anyone can call this once the bait is in place.
    function arm() external {
        if (brokenAt != 0) revert AlreadyBroken();
        if (armedAt != 0) revert AlreadyArmed();
        uint256 balance = token.balanceOf(address(this));
        if (balance < BAIT_AMOUNT) revert NotEnoughBait(balance);

        armedAt = block.timestamp;
        emit Armed(balance, block.timestamp);
    }

    /// @notice Take everything. Needs a signature from the key nobody has.
    /// @param recipient Where the tokens go. The signature covers it, so a copied one is useless.
    /// @param signature 65-byte (r, s, v) low-s signature over claimDigest(recipient).
    function claim(address recipient, bytes calldata signature) external {
        if (brokenAt != 0) revert AlreadyBroken();
        if (recipient == address(0) || recipient == address(this)) revert BadRecipient();

        (address signer, ECDSA.RecoverError err,) =
            ECDSA.tryRecover(claimDigest(recipient), signature);
        if (err != ECDSA.RecoverError.NoError || signer != baitAddress) revert WrongKey();

        brokenAt = block.timestamp;
        brokenAtBlock = block.number;
        uint256 amount = token.balanceOf(address(this));
        emit QDay(recipient, amount, block.timestamp);
        token.safeTransfer(recipient, amount);
    }

    /// @notice The public alarm. True once the lock has been broken, forever.
    function isBroken() external view returns (bool) {
        return brokenAt != 0;
    }

    /// @notice The exact digest a thief must sign. Bound to this chain, contract and recipient.
    function claimDigest(address recipient) public view returns (bytes32) {
        return _hashTypedDataV4(keccak256(abi.encode(CLAIM_TYPEHASH, recipient)));
    }

    /// @dev Virtual only so tests can swap in a key they hold. This contract is what gets deployed.
    function _deriveKey(bytes32 seed_)
        internal
        view
        virtual
        returns (uint256 counter, uint256 x, uint256 y)
    {
        return BaitKey.derive(seed_);
    }
}
