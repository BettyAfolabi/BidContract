// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "forge-std/console.sol";
import "../src/BidContract.sol";
import "../src/DHToken.sol";
import "../src/Error/BiddingErrors.sol";

contract FashionAuctionTest is Test {
    DHToken public token;
    FashionAuction public auction;

    address public owner = address(0x1);
    address public bidder1 = address(0x2);
    address public bidder2 = address(0x3);

    uint256 public constant InitialSupply = 1000000;
    uint256 public constant AuctionDuration = 3 hours;
    uint256 public constant TokenAmount = 1000 * 1e18;

    event BidPlaced(address indexed bidder, uint256 amount, uint256 bonus);
    event BonusPaid(address indexed previousBidder, uint256 bonus);
    event AuctionEnded(address indexed winner, uint256 amount);

    function setUp() public {
        vm.prank(owner);
        token = new DHToken("DH Token", "DHT", 18, InitialSupply);

        vm.prank(owner);
        auction = new FashionAuction(address(token), AuctionDuration);
        
        vm.startPrank(owner);
        token.transfer(bidder1, TokenAmount);
        token.transfer(bidder2, TokenAmount);
        vm.stopPrank();
        
        vm.prank(bidder1);
        token.approve(address(auction), type(uint256).max);
        
        vm.prank(bidder2);
        token.approve(address(auction), type(uint256).max);
    }

     function test_FirstBid() public {
        uint256 bidAmount = 100 * 1e18;
        uint256 balanceBefore = token.balanceOf(bidder1);
        
        vm.expectEmit(true, false, false, true);
        emit BidPlaced(bidder1, bidAmount, 0);
        
        vm.prank(bidder1);
        auction.placeBid(bidAmount);
        
        assertEq(auction.highestBid(), bidAmount);
        assertEq(auction.highestBidder(), bidder1);
        assertEq(token.balanceOf(bidder1), balanceBefore - bidAmount);
        assertEq(token.balanceOf(address(auction)), bidAmount);
    }

    function test_CalculateBonus() public {
        uint256 bidAmount = 1000 * 1e18;
        uint256 expectedBonus = bidAmount / 10;
        
        assertEq(auction.calculateBonus(bidAmount), expectedBonus);
    }
    
    function test_HigherBidWithBonus() public {
        uint256 firstBid = 100 * 1e18;
        uint256 secondBid = 200 * 1e18;
        uint256 expectedBonus = secondBid / 10; 
        
        vm.prank(bidder1);
        auction.placeBid(firstBid);
        
        uint256 bidder1BalanceBefore = token.balanceOf(bidder1);
        uint256 bidder2BalanceBefore = token.balanceOf(bidder2);
        
        vm.expectEmit(true, false, false, true);
        emit BonusPaid(bidder1, expectedBonus);
        
        vm.expectEmit(true, false, false, true);
        emit BidPlaced(bidder2, secondBid, expectedBonus);
        
        vm.prank(bidder2);
        auction.placeBid(secondBid);
        
        assertEq(auction.highestBid(), secondBid);
        assertEq(auction.highestBidder(), bidder2);

        assertEq(token.balanceOf(bidder1), bidder1BalanceBefore + firstBid + expectedBonus);
        assertEq(token.balanceOf(bidder2), bidder2BalanceBefore - secondBid - expectedBonus);
        assertEq(token.balanceOf(address(auction)), secondBid);
    }

    function test_BidTooLow() public {
        uint256 firstBid = 100 * 1e18;
        uint256 lowBid = 50 * 1e18;
        
        vm.prank(bidder1);
        auction.placeBid(firstBid);
        
        vm.expectRevert(BID_TOO_LOW.selector);
        vm.prank(bidder2);
        auction.placeBid(lowBid);
    }

    function test_BidAfterAuctionEnds() public {
        vm.warp(block.timestamp + AuctionDuration + 1);
        
        vm.expectRevert(AUCTION_NOT_ACTIVE.selector);
        vm.prank(bidder1);
        auction.placeBid(100 * 1e18);
    }

    function testEndAuction() public {
        uint256 bidAmount = 100 * 1e18;
        
        vm.prank(bidder1);
        auction.placeBid(bidAmount);
        
        vm.warp(block.timestamp + AuctionDuration + 1);
        
        vm.expectEmit(true, false, false, true);
        emit AuctionEnded(bidder1, bidAmount);
        
        auction.endAuction();
        
        assertEq(auction.auctionEnded(), true);
    }

}