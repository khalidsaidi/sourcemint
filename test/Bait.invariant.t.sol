// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Test, Vm } from "forge-std/Test.sol";
import { Bait } from "../src/Bait.sol";
import { SourceMint } from "../src/SourceMint.sol";
import { KnownKeyBait } from "./mocks/KnownKeyBait.sol";

/// @dev Pokes Bait every way an outsider can. Only validClaim holds the real key.
contract BaitHandler is Test {
    uint256 constant KEY = 0xBA17;

    Bait public immutable bait;
    SourceMint public immutable token;

    uint256 public deposited;
    uint256 public paidOut;
    uint256 public validClaims;
    uint256 public firstArmedAt;

    constructor(Bait bait_, SourceMint token_) {
        bait = bait_;
        token = token_;
    }

    function deposit(uint256 amount) external {
        amount = bound(amount, 0, token.balanceOf(address(this)));
        token.transfer(address(bait), amount);
        deposited += amount;
    }

    function arm() external {
        try bait.arm() {
            firstArmedAt = block.timestamp;
        } catch { }
    }

    function wait_(uint256 time) external {
        vm.warp(block.timestamp + bound(time, 1, 365 days));
    }

    function forgedClaim(uint256 key, address to) external {
        key = boundPrivateKey(key);
        if (key == KEY) return;
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, bait.claimDigest(to));
        try bait.claim(to, abi.encodePacked(r, s, v)) {
            revert("forged claim accepted");
        } catch { }
    }

    function redirectedClaim(address to) external {
        address signed = makeAddr("signed");
        if (to == signed) return;
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(KEY, bait.claimDigest(signed));
        try bait.claim(to, abi.encodePacked(r, s, v)) {
            revert("redirected claim accepted");
        } catch { }
    }

    /// @dev Token calls made by outsiders. None can touch the bait's balance.
    function pullTokens(address who, uint256 amount) external {
        if (who == address(bait)) return;
        vm.prank(who);
        try token.transferFrom(address(bait), who, bound(amount, 1, type(uint256).max)) {
            revert("bait was pulled");
        } catch { }
    }

    /// @dev Rare on purpose, so runs spend most of their time with the lock intact.
    function validClaim(uint256 dice) external {
        if (dice % 8 != 0) return;
        address to = makeAddr("thief");
        uint256 balance = token.balanceOf(address(bait));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(KEY, bait.claimDigest(to));
        try bait.claim(to, abi.encodePacked(r, s, v)) {
            ++validClaims;
            paidOut += balance;
        } catch { }
    }
}

/// forge-config: default.invariant.fail-on-revert = true
/// forge-config: default.invariant.runs = 256
/// forge-config: default.invariant.depth = 100
contract BaitInvariantTest is Test {
    Bait bait;
    SourceMint token;
    BaitHandler handler;

    function setUp() public {
        vm.warp(1_800_000_000);
        token = new SourceMint(1_000_000 ether);
        Vm.Wallet memory w = vm.createWallet(0xBA17);
        bait = new KnownKeyBait(token, w.publicKeyX, w.publicKeyY);
        handler = new BaitHandler(bait, token);
        token.transfer(address(handler), 1_000_000 ether);
        targetContract(address(handler));
    }

    function invariant_TokensLeaveOnlyThroughAValidClaim() public view {
        assertEq(token.balanceOf(address(bait)), handler.deposited() - handler.paidOut());
        if (handler.validClaims() == 0) assertEq(handler.paidOut(), 0);
    }

    function invariant_AlarmMatchesClaims() public view {
        assertLe(handler.validClaims(), 1);
        assertEq(bait.isBroken(), handler.validClaims() == 1);
    }

    function invariant_ArmTimeNeverMoves() public view {
        assertEq(bait.armedAt(), handler.firstArmedAt());
    }
}
