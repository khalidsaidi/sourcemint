// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Script, console } from "forge-std/Script.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { Bait } from "../src/Bait.sol";

/// @notice Deploys Bait only. It never moves tokens: funding the bait is a separate, manual,
///         irreversible step.
/// @dev Env: TOKEN, BITCOIN_HEIGHT, BITCOIN_HASH. Sign with `--account`, never a raw key.
contract DeployBait is Script {
    function run() external returns (Bait bait) {
        IERC20 token = IERC20(vm.envAddress("TOKEN"));
        require(token.totalSupply() >= 890_000 ether, "TOKEN has too little supply");

        vm.startBroadcast();
        bait = new Bait(token, vm.envUint("BITCOIN_HEIGHT"), vm.envBytes32("BITCOIN_HASH"));
        vm.stopBroadcast();

        console.log("Bait         ", address(bait));
        console.log("Key address  ", bait.baitAddress());
        console.log("Key counter  ", bait.keyCounter());
    }
}
