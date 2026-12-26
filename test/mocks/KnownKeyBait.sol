// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { Bait } from "../../src/Bait.sol";

/// @dev Listed first in the inheritance below, so the key is stored before Bait's constructor runs.
abstract contract PresetKey {
    uint256 internal presetX;
    uint256 internal presetY;

    constructor(uint256 x, uint256 y) {
        presetX = x;
        presetY = y;
    }
}

/// @dev Bait with a key the tests hold. Everything except the key derivation is the real contract.
contract KnownKeyBait is PresetKey, Bait {
    constructor(IERC20 token_, uint256 x, uint256 y) PresetKey(x, y) Bait(token_, 0, bytes32(0)) { }

    function _deriveKey(bytes32) internal view override returns (uint256, uint256, uint256) {
        return (0, presetX, presetY);
    }
}
