// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { AccessControl } from "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title Rebase Token
 * @author 0xVoidwalker
 * @notice A cross chain rebase token that incentivize users to deposit into a vault
 * @notice The interest rate in the smart contractcan only decrease
 */
contract RebaseToken is ERC20, Ownable, AccessControl {
    error RebaseToken__InterestRateCanOnlyDecrease(
        uint256 oldRate,
        uint256 newRate
    );

    uint256 private s_interestRate = 5e10;
    uint256 public constant PRECISION_FACTOR = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");
    mapping(address => uint256) private s_userInterestRates;
    mapping(address => uint256) private s_userLastUpdatedTimestamp;

    event InterestRateSet(uint256 newRate);

    constructor() ERC20("Rebase Token", "RBT") Ownable(msg.sender) {}

    function grantMintAndBurnRole(address _account) external onlyOwner {
        _grantRole(MINT_AND_BURN_ROLE, _account);
    }

    /**
     * @notice set the interest rate for the rebase token
     * @param _newRate new interest rate to set
     * @dev the interest rate can only decrease, if the new rate is greater than the current rate, the transaction will revert
     */
    function setInterestRate(uint256 _newRate) external onlyOwner {
        if (_newRate > s_interestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease(
                s_interestRate,
                _newRate
            );
        }

        s_interestRate = _newRate;
        emit InterestRateSet(_newRate);
    }

    /**
     *
     * @param _to address to mint token amount
     * @param _amount amount to mint
     */
    function mint(address _to, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        _mintAccruedInterest(_to);
        s_userInterestRates[_to] = s_interestRate;
        _mint(_to, _amount);
    }

    /**
     * @notice get the interest rate for a user
     * @param _user user we want to get interate rate for
     */
    function getUserInterestRate(
        address _user
    ) external view returns (uint256) {
        return s_userInterestRates[_user];
    }

    /**
     * @notice get the balance of a user, including the accrued interest since the last update
     * @param _user user we want to get the balance for
     */
    function balanceOf(address _user) public view override returns (uint256) {
         return (super.balanceOf(_user) * _calculateUserAccumulatedInterestSinceLastUpdate(_user)) / PRECISION_FACTOR;
    }

    function _calculateUserAccumulatedInterestSinceLastUpdate(
        address _user
    ) internal view returns (uint256 linearInterest) {
        uint256 timeDifference = block.timestamp - s_userLastUpdatedTimestamp[_user];
        linearInterest = (s_userInterestRates[_user] * timeDifference) + PRECISION_FACTOR;
    }

    /**
     * @notice mint the accrued interest for a user since the last update, and update the last updated timestamp
     * @param _to address to mint the accrued interest to
     */
    function _mintAccruedInterest(address _to) internal {
        uint256 previousBalance = super.balanceOf(_to);
        uint256 currentBalance = balanceOf(_to);
        uint256 balanceIncrease = currentBalance - previousBalance;

        if (balanceIncrease > 0) {
            _mint(_to, balanceIncrease);
        }

        s_userLastUpdatedTimestamp[_to] = block.timestamp;
    }

    /**
     * @notice gets the user principal balance. This is the user accumulated token excluding the interest
     * @param _user the user whose balance is fetched
     */
    function principalBalanceOf(address _user) external view returns (uint256) {
        return super.balanceOf(_user);
    }

    /**
     * @notice burn a specific amount of tokens from a user, and mint the accrued interest for the user before burning
     * @param _from address to burn token amount from
     * @param _amount amount to burn
     */
    function burn(address _from, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_from);
        }
        _mintAccruedInterest(_from);
        _burn(_from, _amount);
    }

    /**
     * @notice transfer a specific amount of tokens from the sender to the recipient, and mint the accrued interest for both the sender and the recipient before transferring
     * @param _recipient the address of the recipient
     * @param _amount the amount to send to recipient
     */
    function transfer(address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(msg.sender);
        _mintAccruedInterest(_recipient);

        if (_amount == type(uint256).max) {
            _amount = balanceOf(msg.sender);
        }

        if (balanceOf(_recipient) == 0) {
            s_userInterestRates[_recipient] = s_userInterestRates[msg.sender];
        }

        return super.transfer(_recipient, _amount);
    }

    

    function getInterestRate() external view returns (uint256) {
        return s_interestRate;
    }

    /**
     * @notice Transfer tokens from one user to another
     * @param _sender The user token is transferred from
     * @param _recipient address of user token is transferred to
     * @param _amount the amount being transferred
     * @return True if the transfer was successful
     */
    function transferFrom(address _sender, address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(_sender);
        _mintAccruedInterest(_recipient);

        if (_amount == type(uint256).max) {
            _amount = balanceOf(_sender);
        }

        if (balanceOf(_recipient) == 0) {
            s_userInterestRates[_recipient] = s_userInterestRates[_sender];
        }

        return super.transferFrom(_sender, _recipient, _amount);
    }
}
