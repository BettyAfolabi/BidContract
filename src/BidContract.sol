// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IDHToken } from "./DHToken.sol";
import "./Error/BiddingErrors.sol";

contract FashionAuction {
    IDHToken public immutable token;
    address public immutable owner;
    
    uint256 public highestBid;
    address public highestBidder;
    uint256 public auctionEndTime;
    bool public auctionEnded;

    mapping(address => uint256) public bidderAmounts;
    address[] public bidders;
    mapping(address => bool) public hasBid;

    event BidPlaced(address indexed bidder, uint256 amount, uint256 bonus);
    event BonusPaid(address indexed previousBidder, uint256 bonus);
    event AuctionEnded(address indexed winner, uint256 amount);
    event TokensWithdrawn(address indexed bidder, uint256 amount);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NOT_OWNER();
        _;
    }
    
    modifier auctionActive() {
        if (block.timestamp >= auctionEndTime || auctionEnded) revert AUCTION_NOT_ACTIVE();
        _;
    }
    
    constructor(address _token, uint256 _auctionDuration) {
        token = IDHToken(_token);
        owner = msg.sender;
        auctionEndTime = block.timestamp + _auctionDuration;
    }
    
    function placeBid(uint256 _amount) external auctionActive {
        if (_amount == 0) revert INVALID_BID_AMOUNT();
        if (_amount <= highestBid) revert BID_TOO_LOW();
        
        uint256 bonus = 0;
        if (highestBidder != address(0)) {
            bonus = _amount / 10; 
            
            uint256 totalRequired = _amount + bonus;
            require(token.transferFrom(msg.sender, address(this), totalRequired), "Token transfer failed");
            uint256 refundAmount = highestBid + bonus;
            require(token.transfer(highestBidder, refundAmount), "Bonus payment failed");
            
            emit BonusPaid(highestBidder, bonus);
        } else {
            require(token.transferFrom(msg.sender, address(this), _amount), "Token transfer failed");
        }
        
        if (!hasBid[msg.sender]) {
            bidders.push(msg.sender);
            hasBid[msg.sender] = true;
        }
        
        highestBid = _amount;
        highestBidder = msg.sender;
        bidderAmounts[msg.sender] = _amount;
        
        emit BidPlaced(msg.sender, _amount, bonus);
    }

    function getBidder(uint256 index) external view returns (address) {
        require(index < bidders.length, "Index out of bounds");
        return bidders[index];
    }
    
    function calculateBonus(uint256 newBidAmount) external pure returns (uint256) {
        return newBidAmount / 10; 
    }
    
    function endAuction() external {
        if (block.timestamp < auctionEndTime) revert AUCTION_STILL_ACTIVE();
        if (auctionEnded) revert AUCTION_HAS_ENDED();
        
        auctionEnded = true;
        
        emit AuctionEnded(highestBidder, highestBid);
    }
    
    function withdrawWinnings() external onlyOwner {
        if (!auctionEnded) revert AUCTION_STILL_ACTIVE();
        if (highestBid == 0) revert NOT_ENOUGH_BALANCE();
        
        uint256 amount = highestBid;
        highestBid = 0; 
        
        require(token.transfer(owner, amount), "Withdrawal failed");
        
        emit TokensWithdrawn(owner, amount);
    }

}