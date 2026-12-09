// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {ERC721URIStorage} from "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title SamNFT
/// @notice ERC-721 tokens that own and control their corresponding samWallet accounts.
contract SamNFT is ERC721URIStorage, Ownable {
    error ZeroAddress();
    error InvalidEscrow();
    error RestrictedTransfer();

    address public escrow;
    event EscrowConfigured(address indexed escrow);

    uint256 private _nextTokenId = 1;

    constructor(address initialOwner) ERC721("samWallet NFT", "SAMNFT") {
        if (initialOwner == address(0)) revert ZeroAddress();
        _transferOwnership(initialOwner);
    }

    /// @notice Mints the next NFT and assigns its metadata URI.
    function safeMint(address recipient, string calldata metadataURI)
        external
        onlyOwner
        returns (uint256 tokenId)
    {
        if (recipient == address(0)) revert ZeroAddress();

        tokenId = _nextTokenId++;
        _safeMint(recipient, tokenId);
        _setTokenURI(tokenId, metadataURI);
    }

    function configureEscrow(address escrow_) external onlyOwner {
        if (escrow != address(0) || escrow_.code.length == 0) revert InvalidEscrow();
        escrow = escrow_;
        emit EscrowConfigured(escrow_);
    }

    function settleTransfer(address from, address to, uint256 tokenId) external {
        if (msg.sender != escrow) revert RestrictedTransfer();
        _safeTransfer(from, to, tokenId, "");
    }

    function _beforeTokenTransfer(address from, address to, uint256 firstTokenId, uint256 batchSize)
        internal
        override
    {
        if (from != address(0) && msg.sender != escrow) revert RestrictedTransfer();
        super._beforeTokenTransfer(from, to, firstTokenId, batchSize);
    }
}
