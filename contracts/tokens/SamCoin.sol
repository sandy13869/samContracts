// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Burnable} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title SamCoin
/// @notice The fungible utility token used by the samWallet ecosystem.
contract SamCoin is ERC20, ERC20Burnable, Ownable {
    error ZeroAddress();

    constructor(address initialOwner, uint256 initialSupply) ERC20("samCoin", "SAM") {
        if (initialOwner == address(0)) revert ZeroAddress();

        _mint(initialOwner, initialSupply);
        _transferOwnership(initialOwner);
    }

    /// @notice Creates additional SAM tokens. Restricted to the contract owner.
    function mint(address recipient, uint256 amount) external onlyOwner {
        if (recipient == address(0)) revert ZeroAddress();
        _mint(recipient, amount);
    }
}
