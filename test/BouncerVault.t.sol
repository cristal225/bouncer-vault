// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;
import {Test} from "forge-std/Test.sol";
import {BouncerVault} from "../src/BouncerVault.sol";

contract Greedy {
    BouncerVault public vault;
    uint256 public again;
    function open(address friend) external payable returns (BouncerVault) {
        return vault = new BouncerVault{value: msg.value}(friend, 1 ether, 23 hours, 7 hours);
    }
    function go() external { vault.send(address(this), 1 ether); }
    receive() external payable {
        if (msg.sender == address(vault)) try vault.send(address(this), 1 ether) { again++; } catch {}
    }
}

contract BouncerVaultTest is Test {
    BouncerVault vault;
    address friend = makeAddr("friend");
    address shop = makeAddr("shop");
    uint256 constant DAY = 20_000 days;
    uint256 constant NIGHT = DAY + 3 hours + 14 minutes; // 03:14 UTC
    receive() external payable {}

    function setUp() public {
        vm.warp(DAY + 14 hours);
        vault = new BouncerVault{value: 100 ether}(friend, 1 ether, 23 hours, 7 hours);
        vm.warp(NIGHT);
    }
    function test_dayIsFree() public {
        vm.warp(DAY + 14 hours);
        vault.send(shop, 40 ether);
        assertEq(shop.balance, 40 ether);
    }
    function test_nightStopsOverLimit() public {
        vm.expectRevert(abi.encodeWithSelector(BouncerVault.OverLimit.selector, 1 ether));
        vault.send(shop, 4 ether);
    }
    function test_splittingDoesNotHelp() public {
        vault.send(shop, 1 ether);
        for (uint256 i; i < 3; i++) { vm.expectRevert(); vault.send(shop, 1 ether); }
        assertEq(shop.balance, 1 ether);
    }
    function test_midnightIsNotANewBudget() public {
        vm.warp(DAY + 23 hours + 30 minutes);
        vault.send(shop, 1 ether);
        vm.warp(DAY + 24 hours + 30 minutes);
        vm.expectRevert(); vault.send(shop, 1);
        vm.warp(DAY + 47 hours);
        vault.send(shop, 1 ether); // next night
    }
    function test_raiseWaits24Hours() public {
        vault.setLimit(5 ether);
        assertEq(vault.limit(), 1 ether);
        vm.warp(NIGHT + 24 hours - 1); assertEq(vault.limit(), 1 ether);
        vm.warp(NIGHT + 24 hours); assertEq(vault.limit(), 5 ether);
    }
    function test_lowerIsInstantAndCancelsRaise() public {
        vault.setLimit(5 ether);
        vault.setLimit(0.2 ether);
        vm.warp(NIGHT + 3 days);
        assertEq(vault.limit(), 0.2 ether);
    }
    function test_askingAgainRestartsTheWait() public {
        vault.setLimit(2 ether);
        vm.warp(NIGHT + 23 hours); vault.setLimit(50 ether);
        vm.warp(NIGHT + 24 hours); assertEq(vault.limit(), 1 ether);
    }
    function test_friendSignsOnce() public {
        uint256 id = vault.ask(shop, 4 ether);
        vm.expectRevert(BouncerVault.NotFriend.selector); vault.sign(id);
        vm.prank(friend); vault.sign(id);
        assertEq(shop.balance, 4 ether);
        vm.prank(friend); vm.expectRevert(BouncerVault.NothingToSign.selector); vault.sign(id);
    }
    function test_swapAfterAskingIsCaught() public {
        uint256 id = vault.ask(shop, 1 ether);
        vault.ask(shop, 90 ether);
        vm.prank(friend); vm.expectRevert(BouncerVault.NothingToSign.selector); vault.sign(id);
    }
    function test_requestExpires() public {
        uint256 id = vault.ask(shop, 4 ether);
        vm.warp(NIGHT + 12 hours + 1);
        vm.prank(friend); vm.expectRevert(BouncerVault.NothingToSign.selector); vault.sign(id);
    }
    function test_reentryGetsNothingExtra() public {
        Greedy g = new Greedy();
        g.open{value: 10 ether}(friend);
        g.go();
        assertEq(address(g).balance, 1 ether);
        assertEq(g.again(), 0);
    }
    function test_strangersAndBadSetup() public {
        vm.prank(friend); vm.expectRevert(BouncerVault.NotOwner.selector); vault.send(friend, 1);
        vm.expectRevert(BouncerVault.BadSetup.selector); new BouncerVault(address(this), 1, 23 hours, 7 hours);
        vm.expectRevert(BouncerVault.BadSetup.selector); new BouncerVault(friend, 1, 7 hours, 23 hours);
    }
    /// Random amounts at random moments of one night never add up past the limit.
    function testFuzz_oneNightOneLimit(uint96[12] memory amounts, uint32[12] memory when) public {
        uint256 start = DAY + 23 hours;
        uint256 clock = start;
        for (uint256 i; i < 12; i++) {
            clock += uint256(when[i]) % (start + 8 hours - clock);
            vm.warp(clock);
            try vault.send(shop, uint256(amounts[i]) % 2 ether) {} catch {}
        }
        assertLe(shop.balance, 1 ether);
    }
}
