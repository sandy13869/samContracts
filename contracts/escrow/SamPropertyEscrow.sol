// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import {SamNFT} from "../tokens/SamNFT.sol";
import {SamWalletFactory} from "../registry/SamWalletFactory.sol";
import {SamBuyerFactory} from "../account/SamBuyerFactory.sol";

contract SamPropertyEscrow is ReentrancyGuard {
    using SafeERC20 for IERC20;

    enum Status { None, Listed, Funded, Settled, Cancelled }

    struct Sale {
        uint256 tokenId;
        address seller;
        address buyer;
        uint256 price;
        uint48 deadline;
        Status status;
    }

    error InvalidSale();
    error Unauthorized();
    error InvalidConfiguration();

    IERC20 public immutable coin;
    SamNFT public immutable nft;
    SamWalletFactory public immutable wallets;
    SamBuyerFactory public immutable buyers;
    address public immutable settlementAgent;

    uint256 public nextSaleId = 1;
    mapping(uint256 => Sale) public sales;
    mapping(uint256 => uint256) public activeSale;

    event Listed(uint256 indexed saleId, uint256 indexed tokenId, address indexed buyer, address seller, uint256 price, uint48 deadline);
    event Funded(uint256 indexed saleId);
    event Settled(uint256 indexed saleId, address indexed wallet);
    event Cancelled(uint256 indexed saleId, bool refunded);

    constructor(IERC20 coin_, SamNFT nft_, SamWalletFactory wallets_, SamBuyerFactory buyers_, address agent_) {
        if (address(coin_).code.length == 0 || address(buyers_).code.length == 0
            || agent_ == address(0) || address(wallets_.nft()) != address(nft_)) {
            revert InvalidConfiguration();
        }
        coin = coin_;
        nft = nft_;
        wallets = wallets_;
        buyers = buyers_;
        settlementAgent = agent_;
    }

    function list(uint256 tokenId, address buyer, uint256 price, uint48 deadline)
        external
        returns (uint256 saleId)
    {
        if (nft.ownerOf(tokenId) != msg.sender) revert Unauthorized();
        if (nft.escrow() != address(this) || activeSale[tokenId] != 0 || price == 0
            || deadline <= block.timestamp || buyer == msg.sender || !buyers.isAccount(buyer)) {
            revert InvalidSale();
        }
        saleId = nextSaleId++;
        activeSale[tokenId] = saleId;
        sales[saleId] = Sale(tokenId, msg.sender, buyer, price, deadline, Status.Listed);
        emit Listed(saleId, tokenId, buyer, msg.sender, price, deadline);
    }

    function fund(uint256 saleId, uint256 amount) external nonReentrant {
        Sale storage sale = sales[saleId];
        if (msg.sender != sale.buyer) revert Unauthorized();
        if (sale.status != Status.Listed || block.timestamp >= sale.deadline || amount != sale.price) {
            revert InvalidSale();
        }
        sale.status = Status.Funded;
        coin.safeTransferFrom(msg.sender, address(this), amount);
        emit Funded(saleId);
    }

    function settle(uint256 saleId) external nonReentrant {
        if (msg.sender != settlementAgent) revert Unauthorized();
        Sale storage sale = sales[saleId];
        if (sale.status != Status.Funded || block.timestamp >= sale.deadline) revert InvalidSale();

        sale.status = Status.Settled;
        delete activeSale[sale.tokenId];
        nft.settleTransfer(sale.seller, sale.buyer, sale.tokenId);
        address wallet = wallets.createWallet(sale.tokenId);
        coin.safeTransfer(sale.seller, sale.price);
        emit Settled(saleId, wallet);
    }

    function cancel(uint256 saleId) external nonReentrant {
        Sale storage sale = sales[saleId];
        bool funded = sale.status == Status.Funded;
        if (sale.status != Status.Listed && !funded) revert InvalidSale();
        if (block.timestamp < sale.deadline && (funded || msg.sender != sale.seller)) {
            revert Unauthorized();
        }
        sale.status = Status.Cancelled;
        delete activeSale[sale.tokenId];
        if (funded) coin.safeTransfer(sale.buyer, sale.price);
        emit Cancelled(saleId, funded);
    }
}
