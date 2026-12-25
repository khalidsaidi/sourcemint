// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Test, Vm } from "forge-std/Test.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { Bait } from "../src/Bait.sol";
import { BaitKey } from "../src/BaitKey.sol";

contract BaitKeyTest is Test {
    /// @dev Vector produced by script/verify_key.py --hash 0x00..01, which shares no code with
    /// this.
    function test_MatchesIndependentScript() public view {
        (uint256 counter, uint256 x, uint256 y) = BaitKey.derive(bytes32(uint256(1)));
        assertEq(counter, 4);
        assertEq(x, 0x670528a2e09cf6e81a29b1b19a8e29cee9b8b5f6a7088b8cd45f4d49b6ebab30);
        assertEq(y, 0xbf9310908e94ff028977eabadbe525cb4de6b20e060cc44e8adaa754c7e6a9bc);
        assertEq(BaitKey.toAddress(x, y), 0x7563C17bC771BCFfafE299deF73AAFe81Da3834D);
    }

    function testFuzz_PointIsOnCurveWithEvenY(bytes32 seed) public view {
        (uint256 counter, uint256 x, uint256 y) = BaitKey.derive(seed);
        assertLt(x, BaitKey.P);
        assertLt(y, BaitKey.P);
        assertEq(y & 1, 0);
        assertEq(
            mulmod(y, y, BaitKey.P),
            addmod(mulmod(mulmod(x, x, BaitKey.P), x, BaitKey.P), 7, BaitKey.P)
        );
        assertEq(x, uint256(keccak256(abi.encode(BaitKey.DOMAIN, seed, counter))));
    }

    function testFuzz_AddressMatchesRealWallets(uint256 key) public {
        key = boundPrivateKey(key);
        Vm.Wallet memory w = vm.createWallet(key);
        assertEq(BaitKey.toAddress(w.publicKeyX, w.publicKeyY), vm.addr(key));
    }

    function test_ConstructorExposesTheWholeDerivation() public {
        bytes32 seed = keccak256("some block hash");
        Bait bait = new Bait(IERC20(address(1)), 981_615, seed);
        (uint256 counter, uint256 x, uint256 y) = BaitKey.derive(seed);
        assertEq(bait.bitcoinHeight(), 981_615);
        assertEq(bait.seed(), seed);
        assertEq(bait.keyCounter(), counter);
        assertEq(bait.keyX(), x);
        assertEq(bait.keyY(), y);
        assertEq(bait.baitAddress(), BaitKey.toAddress(x, y));
    }
}
