// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Test, Vm } from "forge-std/Test.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { Bait } from "../src/Bait.sol";
import { SourceMint } from "../src/SourceMint.sol";
import { AlarmedVault, IQDayAlarm } from "../src/examples/AlarmedVault.sol";
import { KnownKeyBait } from "./mocks/KnownKeyBait.sol";
import { ReentrantToken } from "./mocks/ReentrantToken.sol";

contract BaitTest is Test {
    uint256 constant BAIT = 890_000 ether;
    uint256 constant KEY = 0xBA17;
    uint256 constant N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;

    SourceMint token;
    Bait bait;
    address thief = makeAddr("thief");
    address other = makeAddr("other");

    event Armed(uint256 balance, uint256 timestamp);
    event QDay(address indexed recipient, uint256 amount, uint256 timestamp);

    function setUp() public {
        vm.warp(1_800_000_000);
        vm.roll(1000);
        token = new SourceMint(1_000_000 ether);
        bait = _knownKeyBait(token);
    }

    function _knownKeyBait(IERC20 token_) internal returns (Bait) {
        Vm.Wallet memory w = vm.createWallet(KEY);
        return new KnownKeyBait(token_, w.publicKeyX, w.publicKeyY);
    }

    function _sign(uint256 key, bytes32 digest) internal pure returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, digest);
        return abi.encodePacked(r, s, v);
    }

    function _claimSig(address to) internal view returns (bytes memory) {
        return _sign(KEY, bait.claimDigest(to));
    }

    function _fundAndArm() internal {
        token.transfer(address(bait), BAIT);
        bait.arm();
    }

    // --- arming ---

    function test_ArmNeedsEveryLastToken() public {
        token.transfer(address(bait), BAIT - 1);
        vm.expectRevert(abi.encodeWithSelector(Bait.NotEnoughBait.selector, BAIT - 1));
        bait.arm();
        assertEq(bait.armedAt(), 0);

        token.transfer(address(bait), 1);
        vm.expectEmit(address(bait));
        emit Armed(BAIT, block.timestamp);
        vm.prank(other); // anyone
        bait.arm();
        assertEq(bait.armedAt(), block.timestamp);
        assertFalse(bait.isBroken());
    }

    function test_ArmOnlyOnce() public {
        _fundAndArm();
        uint256 at = bait.armedAt();
        vm.warp(block.timestamp + 1 days);
        vm.expectRevert(Bait.AlreadyArmed.selector);
        bait.arm();
        assertEq(bait.armedAt(), at);
    }

    function test_CannotArmAfterQDay() public {
        bait.claim(thief, _claimSig(thief));
        token.transfer(address(bait), BAIT);
        vm.expectRevert(Bait.AlreadyBroken.selector);
        bait.arm();
    }

    // --- claiming ---

    function test_ClaimTakesEverythingAndTripsTheAlarm() public {
        _fundAndArm();
        token.transfer(address(bait), 5 ether);
        vm.warp(block.timestamp + 400 days);
        vm.roll(9999);

        bytes memory sig = _claimSig(thief);
        vm.expectEmit(address(bait));
        emit QDay(thief, BAIT + 5 ether, block.timestamp);
        vm.prank(other); // anyone may relay; the money still goes to the signed recipient
        bait.claim(thief, sig);

        assertTrue(bait.isBroken());
        assertEq(bait.brokenAt(), block.timestamp);
        assertEq(bait.brokenAtBlock(), 9999);
        assertEq(token.balanceOf(thief), BAIT + 5 ether);
        assertEq(token.balanceOf(address(bait)), 0);
    }

    function test_ClaimWorksBeforeArming() public {
        token.transfer(address(bait), 1 ether);
        bait.claim(thief, _claimSig(thief));
        assertTrue(bait.isBroken());
        assertEq(token.balanceOf(thief), 1 ether);
    }

    function test_ClaimTripsTheAlarmEvenWhenEmpty() public {
        bait.claim(thief, _claimSig(thief));
        assertTrue(bait.isBroken());
    }

    function test_ReplayFails() public {
        _fundAndArm();
        bytes memory sig = _claimSig(thief);
        bait.claim(thief, sig);
        token.transfer(address(bait), 1 ether);
        vm.expectRevert(Bait.AlreadyBroken.selector);
        bait.claim(thief, sig);
    }

    function test_AlteredRecipientFails() public {
        _fundAndArm();
        bytes memory sig = _claimSig(thief);
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(other, sig);
        assertFalse(bait.isBroken());
    }

    function test_WrongChainFails() public {
        _fundAndArm();
        bytes memory sig = _claimSig(thief);
        vm.chainId(block.chainid + 1);
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(thief, sig);
    }

    function test_SignatureForAnotherBaitFails() public {
        _fundAndArm();
        Bait twin = _knownKeyBait(token);
        bytes memory sig = _sign(KEY, twin.claimDigest(thief));
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(thief, sig);
    }

    function test_BadRecipientsFail() public {
        bytes memory zeroSig = _claimSig(address(0));
        bytes memory selfSig = _claimSig(address(bait));
        vm.expectRevert(Bait.BadRecipient.selector);
        bait.claim(address(0), zeroSig);
        vm.expectRevert(Bait.BadRecipient.selector);
        bait.claim(address(bait), selfSig);
    }

    function test_HighSSignatureFails() public {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(KEY, bait.claimDigest(thief));
        bytes memory sig =
            abi.encodePacked(r, bytes32(N - uint256(s)), v == 27 ? uint8(28) : uint8(27));
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(thief, sig);
    }

    /// @dev Pins the digest to a hand-written EIP-712 encoding, not the contract's own helper.
    function test_DigestIsStandardEip712() public view {
        bytes32 domain = keccak256(
            abi.encode(
                keccak256(
                    "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
                ),
                keccak256("SourceMint Bait"),
                keccak256("1"),
                block.chainid,
                address(bait)
            )
        );
        bytes32 message = keccak256(abi.encode(keccak256("Claim(address recipient)"), thief));
        assertEq(bait.claimDigest(thief), keccak256(abi.encodePacked("\x19\x01", domain, message)));
    }

    function testFuzz_WrongSignerFails(uint256 key) public {
        key = boundPrivateKey(key);
        vm.assume(key != KEY);
        _fundAndArm();
        bytes memory sig = _sign(key, bait.claimDigest(thief));
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(thief, sig);
        assertEq(token.balanceOf(address(bait)), BAIT);
    }

    function testFuzz_GarbageSignatureFails(bytes calldata junk, address to) public {
        vm.assume(to != address(0) && to != address(bait));
        _fundAndArm();
        vm.expectRevert(Bait.WrongKey.selector);
        bait.claim(to, junk);
        assertFalse(bait.isBroken());
    }

    function testFuzz_ClaimPaysExactlyTheSignedRecipient(address to, uint256 amount) public {
        vm.assume(to != address(0) && to != address(bait) && to != address(this));
        amount = bound(amount, 0, token.totalSupply());
        token.transfer(address(bait), amount);
        bait.claim(to, _claimSig(to));
        assertEq(token.balanceOf(to), amount);
        assertTrue(bait.isBroken());
    }

    function test_ReentrantTokenGetsNothingExtra() public {
        ReentrantToken bad = new ReentrantToken();
        bait = _knownKeyBait(IERC20(address(bad)));
        bad.transfer(address(bait), BAIT);
        bytes memory sig = _claimSig(thief);
        bad.prime(bait, sig);

        bait.claim(thief, sig);

        assertEq(bad.claimError(), Bait.AlreadyBroken.selector);
        assertEq(bad.armError(), Bait.AlreadyBroken.selector);
        assertTrue(bad.alarmSeenDuringTransfer());
        assertEq(bad.balanceOf(thief), BAIT);
    }

    // --- the example consumer ---

    function test_ExampleVaultSwitchesOverOnQDay() public {
        address payable safe = payable(makeAddr("fallback"));
        AlarmedVault vault = new AlarmedVault{ value: 3 ether }(IQDayAlarm(address(bait)), safe);

        vault.withdraw(payable(other), 1 ether);
        assertEq(other.balance, 1 ether);
        vm.expectRevert(AlarmedVault.AlarmQuiet.selector);
        vault.evacuate();
        vm.prank(thief);
        vm.expectRevert(AlarmedVault.NotOwner.selector);
        vault.withdraw(payable(thief), 1 ether);

        bait.claim(thief, _claimSig(thief));

        vm.expectRevert(AlarmedVault.AlarmTripped.selector);
        vault.withdraw(payable(other), 1 ether);
        vault.evacuate();
        assertEq(safe.balance, 2 ether);
    }
}
