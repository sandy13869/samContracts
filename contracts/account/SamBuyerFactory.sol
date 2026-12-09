// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.24;

import {SamBuyerAccount, IEntryPoint} from "./SamBuyerAccount.sol";

contract SamBuyerFactory {
    IEntryPoint public immutable entryPoint;
    mapping(address => bool) public isAccount;

    event AccountCreated(address indexed account, address indexed signer);

    constructor(IEntryPoint entryPoint_) {
        entryPoint = entryPoint_;
    }

    function createAccount(address signer) external returns (SamBuyerAccount account) {
        account = new SamBuyerAccount(entryPoint, signer);
        isAccount[address(account)] = true;
        emit AccountCreated(address(account), signer);
    }
}
