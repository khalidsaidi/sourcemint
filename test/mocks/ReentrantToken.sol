// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { ERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { Bait } from "../../src/Bait.sol";

/// @dev Hostile token that replays the claim, and tries to arm, in the middle of the payout.
contract ReentrantToken is ERC20 {
    Bait public target;
    bytes public signature;
    bytes4 public claimError;
    bytes4 public armError;
    bool public alarmSeenDuringTransfer;

    constructor() ERC20("Hostile", "BAD") {
        _mint(msg.sender, 1_000_000 ether);
    }

    function prime(Bait target_, bytes calldata signature_) external {
        target = target_;
        signature = signature_;
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        if (msg.sender == address(target)) {
            alarmSeenDuringTransfer = target.isBroken();
            try target.claim(to, signature) { }
            catch (bytes memory e) {
                claimError = bytes4(e);
            }
            try target.arm() { }
            catch (bytes memory e) {
                armError = bytes4(e);
            }
        }
        return super.transfer(to, amount);
    }
}
