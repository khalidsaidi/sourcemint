// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IQDayAlarm {
    function isBroken() external view returns (bool);
}

/// @title AlarmedVault
/// @notice Example only, not for real funds. An ETH vault that stops trusting its owner's ordinary
///         key once the alarm trips, and from then on pays out only to a preset fallback.
/// @dev The fallback should be an account that does not depend on ECDSA. A quiet alarm does not
///      mean ordinary keys are safe, so treat this as one signal among several.
contract AlarmedVault {
    IQDayAlarm public immutable alarm;
    address public immutable owner;
    address public immutable fallbackAccount;

    error NotOwner();
    error AlarmTripped();
    error AlarmQuiet();
    error SendFailed();

    constructor(IQDayAlarm alarm_, address fallbackAccount_) payable {
        alarm = alarm_;
        owner = msg.sender;
        fallbackAccount = fallbackAccount_;
    }

    receive() external payable { }

    function withdraw(address payable to, uint256 amount) external {
        if (msg.sender != owner) revert NotOwner();
        if (alarm.isBroken()) revert AlarmTripped();
        _send(to, amount);
    }

    function evacuate() external {
        if (!alarm.isBroken()) revert AlarmQuiet();
        _send(payable(fallbackAccount), address(this).balance);
    }

    function _send(address payable to, uint256 amount) private {
        (bool ok,) = to.call{ value: amount }("");
        if (!ok) revert SendFailed();
    }
}
