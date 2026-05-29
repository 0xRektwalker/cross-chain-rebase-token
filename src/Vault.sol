// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

import {RebaseToken} from "./RebaseToken.sol";
import {IRebaseToken} from "./interfaces/IRebaseToken.sol";
import {console} from "forge-std/console.sol";

contract Vault {
    error Vault__RedeemFailed();
    IRebaseToken private immutable i_rebaseToken;

    event Deposited(address indexed user, uint256 amount);
    event Redeemed(address indexed user, uint256 amount);

    constructor(IRebaseToken _token) {
        i_rebaseToken = _token;
    }

    /**
     * @notice  Allows users deposit ETH into the vault and mint rebase token
     */
    function deposit() external payable {
        uint256 interestRate = i_rebaseToken.getInterestRate();
        i_rebaseToken.mint(msg.sender, msg.value, interestRate);

        emit Deposited(msg.sender, msg.value);
    }

    function redeem(uint256 _amount) external {
        if (_amount == type(uint256).max) {
            _amount = i_rebaseToken.balanceOf(msg.sender);
        }

        i_rebaseToken.burn(msg.sender, _amount);

        (bool success,) = payable(msg.sender).call{value: _amount}("");

        if (!success) {
            revert Vault__RedeemFailed();
        }

        emit Redeemed(msg.sender, _amount);
    }

    function getRebaseTokenAddress() external view returns (address) {
        return address(i_rebaseToken);
    }

    receive() external payable {}
}
