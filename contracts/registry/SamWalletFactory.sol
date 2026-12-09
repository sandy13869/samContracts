// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC6551Registry} from "erc6551/interfaces/IERC6551Registry.sol";

/// @title SamWalletFactory
/// @notice Creates and resolves deterministic samWallet accounts for a single NFT collection.
contract SamWalletFactory {
    error ZeroAddress();

    event WalletCreated(uint256 indexed tokenId, address indexed wallet, address indexed tokenOwner);

    bytes32 public constant DEFAULT_SALT = bytes32(0);

    IERC6551Registry public immutable registry;
    address public immutable implementation;
    IERC721 public immutable nft;

    constructor(address registry_, address implementation_, address nft_) {
        if (registry_ == address(0) || implementation_ == address(0) || nft_ == address(0)) {
            revert ZeroAddress();
        }

        registry = IERC6551Registry(registry_);
        implementation = implementation_;
        nft = IERC721(nft_);
    }

    /// @notice Creates the token-bound wallet, or returns it if it already exists.
    function createWallet(uint256 tokenId) external returns (address wallet) {
        address tokenOwner = nft.ownerOf(tokenId);
        wallet = registry.createAccount(
            implementation, DEFAULT_SALT, block.chainid, address(nft), tokenId
        );
        emit WalletCreated(tokenId, wallet, tokenOwner);
    }

    /// @notice Computes the deterministic wallet address without deploying it.
    function walletOf(uint256 tokenId) external view returns (address) {
        return registry.account(
            implementation, DEFAULT_SALT, block.chainid, address(nft), tokenId
        );
    }
}
