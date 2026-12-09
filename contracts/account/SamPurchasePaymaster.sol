// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.24;

import {BasePaymaster} from "@account-abstraction/contracts/core/BasePaymaster.sol";
import {_packValidationData} from "@account-abstraction/contracts/core/Helpers.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {SamBuyerAccount, IEntryPoint, UserOperation} from "./SamBuyerAccount.sol";

/// @notice Sponsors individual purchase operations approved by the sponsor key.
contract SamPurchasePaymaster is BasePaymaster {
    error InvalidConfiguration();

    address public immutable escrow;
    address public immutable sponsor;
    uint256 public immutable maxSponsoredCost;

    constructor(IEntryPoint entryPoint_, address escrow_, address sponsor_, uint256 maxCost_)
        BasePaymaster(entryPoint_)
    {
        if (escrow_.code.length == 0 || sponsor_ == address(0) || maxCost_ == 0) {
            revert InvalidConfiguration();
        }
        escrow = escrow_;
        sponsor = sponsor_;
        maxSponsoredCost = maxCost_;
    }

    function sponsorshipHash(UserOperation calldata op, uint48 validUntil) public view returns (bytes32) {
        return keccak256(abi.encode(
            block.chainid, address(entryPoint), address(this), validUntil,
            op.sender, op.nonce, keccak256(op.initCode), keccak256(op.callData),
            op.callGasLimit, op.verificationGasLimit, op.preVerificationGas,
            op.maxFeePerGas, op.maxPriorityFeePerGas
        ));
    }

    function _validatePaymasterUserOp(UserOperation calldata op, bytes32, uint256 maxCost)
        internal
        view
        override
        returns (bytes memory, uint256)
    {
        // address (20 bytes) | validUntil (6 bytes) | sponsor ECDSA signature (65 bytes)
        bytes calldata details = op.paymasterAndData;
        bytes calldata callData = op.callData;
        if (details.length != 91 || maxCost > maxSponsoredCost || op.initCode.length != 0
            || callData.length != 100 || bytes4(callData[:4]) != SamBuyerAccount.purchase.selector) {
            return ("", 1);
        }
        (address target,,) = abi.decode(callData[4:], (address, uint256, uint256));
        uint48 validUntil = uint48(bytes6(details[20:26]));
        if (target != escrow || validUntil == 0) return ("", 1);

        (address recovered, ECDSA.RecoverError err) = ECDSA.tryRecover(
            ECDSA.toEthSignedMessageHash(sponsorshipHash(op, validUntil)), details[26:]
        );
        return ("", _packValidationData(err != ECDSA.RecoverError.NoError || recovered != sponsor, validUntil, 0));
    }
}
