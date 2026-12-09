// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC1271} from "@openzeppelin/contracts/interfaces/IERC1271.sol";
import {WebAuthn} from "openzeppelin-v5/utils/cryptography/WebAuthn.sol";
import {P256} from "openzeppelin-v5/utils/cryptography/P256.sol";

/// @notice Immutable WebAuthn credential for an ERC-4337 buyer account.
contract SamPasskey is IERC1271 {
    error InvalidCredential();

    bytes32 public immutable publicKeyX;
    bytes32 public immutable publicKeyY;
    bytes32 public immutable rpIdHash;

    constructor(bytes32 x, bytes32 y, bytes32 rpIdHash_) {
        if (!P256.isValidPublicKey(x, y) || rpIdHash_ == bytes32(0)) revert InvalidCredential();
        publicKeyX = x;
        publicKeyY = y;
        rpIdHash = rpIdHash_;
    }

    function isValidSignature(bytes32 digest, bytes calldata signature) external view returns (bytes4) {
        (bool decoded, WebAuthn.WebAuthnAuth calldata assertion) = WebAuthn.tryDecodeAuth(signature);
        if (!decoded || assertion.authenticatorData.length < 37) return bytes4(0);
        if (bytes32(assertion.authenticatorData[:32]) != rpIdHash) return bytes4(0);
        uint256 clientDataLength = bytes(assertion.clientDataJSON).length;
        if (assertion.typeIndex >= clientDataLength || assertion.challengeIndex >= clientDataLength) {
            return bytes4(0);
        }
        return WebAuthn.verify(abi.encode(digest), assertion, publicKeyX, publicKeyY)
            ? IERC1271.isValidSignature.selector
            : bytes4(0);
    }
}
