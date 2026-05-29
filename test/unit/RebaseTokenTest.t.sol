// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {Vault} from "src/Vault.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { IAccessControl } from "@openzeppelin/contracts/access/IAccessControl.sol";

contract RebaseTokenTest is Test {
    RebaseToken private rebaseToken;
    Vault private vault;

    address public owner = makeAddr("OWNER");
    address public user = makeAddr("USER");
    uint256 private constant STARTING_BALANCE = 10 ether;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");

    function setUp() external {
        vm.startPrank(owner);
        vm.deal(owner, 10 ether);
        rebaseToken = new RebaseToken();
        vault = new Vault(IRebaseToken(address(rebaseToken)));
        addRewardToVault(1 ether);
        rebaseToken.grantMintAndBurnRole(address(vault));
        vm.stopPrank();
    }

    function addRewardToVault(uint256 reward) internal {
        (bool success, ) = payable(address(vault)).call{value: reward}("");
    }

    function testDepositIsLinear(uint256 amount) public {
        amount = bound(amount, 1e4, type(uint96).max);

        vm.startPrank(user);
        vm.deal(user, amount);
        vault.deposit{value: amount}();

        uint256 startingBalance = rebaseToken.balanceOf(user);
        assertEq(startingBalance, amount);

        vm.warp(block.timestamp + 1 hours);

        uint256 midBalance = rebaseToken.balanceOf(user);
        assertGt(midBalance, startingBalance);

        vm.warp(block.timestamp + 1 hours);
        uint256 endBalance = rebaseToken.balanceOf(user);
        assertGt(endBalance, midBalance);

        assertEq(endBalance - midBalance, midBalance - startingBalance);
        vm.stopPrank();
    }

    function testRedeem(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);

        vm.startPrank(user);
        vm.deal(user, amount);
        vault.deposit{value: amount}();

        assertEq(rebaseToken.balanceOf(user), amount);

        vault.redeem(type(uint256).max);

        assertEq(rebaseToken.balanceOf(user), 0);
        assertEq(address(user).balance, amount);
        vm.stopPrank();
    }

    function testRedeemAfterTimePassed(
        uint256 depositAmount,
        uint256 time
    ) public {
        time = bound(time, 1000, 365 days);
        depositAmount = bound(depositAmount, 1e5, type(uint96).max);

        vm.deal(user, depositAmount);
        vm.prank(user);
        vault.deposit{value: depositAmount}();

        vm.warp(block.timestamp + time);
        uint256 balance = rebaseToken.balanceOf(user);
        uint256 rewardsNeeded = balance - depositAmount; // balance should always be >= depositAmount
        vm.deal(address(this), rewardsNeeded);
        addRewardToVault(rewardsNeeded);

        vm.prank(user);
        vault.redeem(type(uint256).max);

        uint256 ethBalance = address(user).balance;

        assertEq(ethBalance, balance);
        assertGt(ethBalance, depositAmount);
    }

    function testTransfer(uint256 amount, uint256 amountToSend) public {
        amount = bound(amount, 1e5 + 1e5, type(uint96).max);
        amountToSend = bound(amountToSend, 1e5, amount - 1e5);

        vm.deal(user, amount);
        vm.prank(user);
        vault.deposit{ value: amount }();

        address recipient = makeAddr("RECIPIENT");
        uint256 userBalance = rebaseToken.balanceOf(user);
        uint256 recipientBalance = rebaseToken.balanceOf(recipient);

        assertEq(userBalance, amount);
        assertEq(recipientBalance, 0);

        vm.prank(owner);
        rebaseToken.setInterestRate(4e10);

        vm.prank(user);
        rebaseToken.transfer(recipient, amountToSend);

        uint256 recipientBalanceAfterTransfer = rebaseToken.balanceOf(recipient);
        uint256 userBalanceAfterTransfer = rebaseToken.balanceOf(user);

        assertEq(recipientBalanceAfterTransfer, amountToSend);
        assertEq(userBalanceAfterTransfer, userBalance - amountToSend);

        console.log(rebaseToken.getUserInterestRate(user));

        assertEq(rebaseToken.getUserInterestRate(user), 5e16);
        assertEq(rebaseToken.getUserInterestRate(recipient), 5e16);
    }   

    function testCannotSetInterestRate(uint256 newInterestRate) public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user));

        vm.prank(user);
        rebaseToken.setInterestRate(newInterestRate);
    }

    function testCannotCallMintAndBurn() public {
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(
            IAccessControl.AccessControlUnauthorizedAccount.selector,
            user,
            MINT_AND_BURN_ROLE
        ));
        rebaseToken.mint(user, 100, rebaseToken.getInterestRate());
        // vm.expectPartialRevert(bytes4(IAccessControl.AccessControlUnauthorizedAccount.selector));

        vm.expectPartialRevert(bytes4(IAccessControl.AccessControlUnauthorizedAccount.selector));
        rebaseToken.burn(user, 100);
    }

    function testGetPrincipalAmount(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        vm.deal(user, amount);
        vm.prank(user);
        vault.deposit{ value: amount }();
        assertEq(rebaseToken.principalBalanceOf(user), amount);

        vm.warp(block.timestamp + 1 hours);
        assertEq(rebaseToken.principalBalanceOf(user), amount);
    }

    function testGetRebaseToken() public view {
        assertEq(vault.getRebaseTokenAddress(), address(rebaseToken));
    }

    function testInterestRateCanOnlyBeDecreased(uint256 newInterestRate) public {
        uint256 initialInterestRate = rebaseToken.getInterestRate();
        newInterestRate = bound(newInterestRate, initialInterestRate + 1, type(uint96).max);

        vm.prank(owner);
        vm.expectPartialRevert(bytes4(RebaseToken.RebaseToken__InterestRateCanOnlyDecrease.selector));
        rebaseToken.setInterestRate(newInterestRate);

        assertEq(rebaseToken.getInterestRate(), initialInterestRate);
    }
}
