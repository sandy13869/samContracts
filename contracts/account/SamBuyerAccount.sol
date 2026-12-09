// SPDX-License-Identifier: GPL-3.0
pragma solidity ^0.8.24;

import {BaseAccount} from "@account-abstraction/contracts/core/BaseAccount.sol";
import {IEntryPoint} from "@account-abstraction/contracts/interfaces/IEntryPoint.sol";
import {UserOperation} from "@account-abstraction/contracts/interfaces/UserOperation.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {SignatureChecker} from "@openzeppelin/contracts/utils/cryptography/SignatureChecker.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {ERC721Holder} from "@openzeppelin/contracts/token/ERC721/utils/ERC721Holder.sol";

interface ISamPurchase {
    function coin() external view returns (IERC20);
    function fund(uint256 saleId, uint256 amount) external;
}

contract SamBuyerAccount is BaseAccount, ERC721Holder {
    using SafeERC20 for IERC20;

    error Unauthorized();
    error InvalidConfiguration();

    IEntryPoint private immutable _entryPoint;
    address public immutable signer;

    constructor(IEntryPoint entryPoint_, address signer_) {
        if (address(entryPoint_).code.length == 0 || signer_ == address(0)) {
            revert InvalidConfiguration();
        }
        _entryPoint = entryPoint_;
        signer = signer_;
    }

    modifier onlyController() {
        if (msg.sender != address(_entryPoint) && msg.sender != signer) revert Unauthorized();
        _;
    }

    receive() external payable {}

    function entryPoint() public view override returns (IEntryPoint) {
        return _entryPoint;
    }

    function purchase(ISamPurchase escrow, uint256 saleId, uint256 amount) external onlyController {
        IERC20 payment = escrow.coin();
        payment.forceApprove(address(escrow), amount);
        escrow.fund(saleId, amount);
        payment.forceApprove(address(escrow), 0);
    }

    function execute(address target, uint256 value, bytes calldata data)
        external
        onlyController
        returns (bytes memory result)
    {
        bool success;
        (success, result) = target.call{value: value}(data);
        if (!success) {
            assembly ("memory-safe") {
                revert(add(result, 32), mload(result))
            }
        }
    }

    function _validateSignature(UserOperation calldata op, bytes32 opHash)
        internal
        view
        override
        returns (uint256)
    {
        bytes32 digest = ECDSA.toEthSignedMessageHash(opHash);
        return SignatureChecker.isValidSignatureNow(signer, digest, op.signature)
            ? 0
            : SIG_VALIDATION_FAILED;
    }
}
