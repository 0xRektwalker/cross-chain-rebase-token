// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

import { Test, console } from "forge-std/Test.sol";
import { RebaseToken } from "src/RebaseToken.sol";
import { Vault } from "src/Vault.sol";
import { IRebaseToken } from "src/interfaces/IRebaseToken.sol";

contract RebaseTokenTest is Test {
    RebaseToken private rebaseToken;
    Vault private vault;

    address public owner = makeAddr("OWNER");
    address public user = makeAddr("USER");
    uint256 private constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        vm.startPrank(owner);
        rebaseToken = new RebaseToken();
        vault = new Vault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(vault));
        (bool success, ) = payable(address(vault)).call{ value: 1 ether }("");
        vm.stopPrank();
    }

    function testDepositIsLinear(uint256 amount) public {
        amount = bound(amount, 1e4, type(uint96).max);

        vm.startPrank(user);
        vm.deal(user, amount);
        vault.deposit { value: amount }();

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
        amount = bound(amount, 1e4, type(uint96).max);

        vm.startPrank(user);
        vm.deal(user, amount);
        vault.deposit{ value: amount }();

        assertEq(rebaseToken.balanceOf(user), amount);

        vault.redeem(type(uint96).max);

        assertEq(rebaseToken.balanceOf(user), 0);
        assertEq(address(user).balance, amount);
        vm.stopPrank();
    }
}