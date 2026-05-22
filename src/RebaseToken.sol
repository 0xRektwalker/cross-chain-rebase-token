// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

import { ERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title Rebase Token
 * @author 0xVoidwalker
 * @notice A cross chain rebase token that incentivize users to deposit into a vault
 * @notice The interest rate in the smart contractcan only decrease
 */
contract RebaseToken is ERC20 {
    uint256 public s_interestRate = 5e10;
    constructor() ERC20("Rebase Token", "RBT") {
        // _mint(msg.sender, 1000 * 10**decimals());
    }

    function setInterestRate(uint256 _newRate) external {
        s_interestRate = _newRate;
    }
}