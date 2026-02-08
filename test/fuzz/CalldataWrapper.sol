// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {
    readInitializeInput,
    readModifyPositionInput,
    readSwapInput,
    readUpdateGrowthPortionsInput,
    readDonateInput
} from "../../contracts/utilities/Calldata.sol";
import "../../contracts/utilities/Memory.sol";
import "../../contracts/utilities/PoolId.sol";
import "../../contracts/utilities/Tag.sol";
import "../../contracts/utilities/X47.sol";
import "../../contracts/utilities/X59.sol";
import "../../contracts/utilities/X127.sol";
import "../../contracts/utilities/Curve.sol";
import "../../contracts/utilities/Kernel.sol";
import "../../contracts/utilities/KernelCompact.sol";

/**
 * @title CalldataWrapper
 * @notice Exposes internal Calldata utility functions for property-based testing.
 * @dev This contract bridges raw calldata reading logic to the fuzzing environment.
 */
contract CalldataWrapper {
    
    /**
     * @notice Verifies initialize input parsing.
     */
    function checkInitialize(
        uint256 unsaltedPoolId,
        Tag tag0,
        Tag tag1,
        X47 poolGrowthPortion,
        uint256[] calldata /* kernelCompactArray */,
        uint256[] calldata /* curveArray */,
        bytes calldata /* hookData */
    ) external view {
        readInitializeInput();

        uint256 pId;
        assembly { pId := mload(_poolId_) }
        assert(pId == derivePoolId(unsaltedPoolId));

        Tag t0;
        Tag t1;
        assembly {
            t0 := mload(_tag0_)
            t1 := mload(_tag1_)
        }
        assert(Tag.unwrap(t0) == Tag.unwrap(tag0));
        assert(Tag.unwrap(t1) == Tag.unwrap(tag1));

        X47 pgp;
        assembly { pgp := mload(_poolGrowthPortion_) }
        assert(X47.unwrap(pgp) == X47.unwrap(poolGrowthPortion));
    }

    /**
     * @notice Verifies modifyPosition input parsing.
     */
    function checkModifyPosition(
        uint256 poolId,
        X59 logPriceMin,
        X59 logPriceMax,
        int256 shares,
        bytes calldata /* hookData */
    ) external view {
        readModifyPositionInput();
        
        uint256 memPoolId;
        assembly { memPoolId := mload(_poolId_) }
        assert(memPoolId == poolId);
        
        X59 memMin;
        X59 memMax;
        assembly {
            memMin := mload(_logPriceMin_)
            memMax := mload(_logPriceMax_)
        }
        assert(X59.unwrap(memMin) == X59.unwrap(logPriceMin));
        assert(X59.unwrap(memMax) == X59.unwrap(logPriceMax));
        
        int256 memShares;
        assembly { memShares := mload(_shares_) }
        assert(memShares == shares);
    }
    
    /**
     * @notice Verifies swap input parsing.
     */
    function checkSwap(
        uint256 poolId,
        int256 /* amountSpecified */,
        X59 logPriceLimit,
        uint256 zeroForOne,
        bytes calldata /* hookData */
    ) external view {
        readSwapInput();
        
        uint256 memPoolId;
        assembly { memPoolId := mload(_poolId_) }
        assert(memPoolId == poolId);
        
        X59 memLimit;
        assembly { memLimit := mload(_logPriceLimit_) }
        assert(X59.unwrap(memLimit) == X59.unwrap(logPriceLimit));

        // Packed zeroForOne extraction check
        uint256 memZ4O;
        assembly { memZ4O := mload(_zeroForOne_) }
        // Note: Memory.sol _zeroForOne_ is mstore8, so we check low byte
        assert(uint8(memZ4O) == uint8(zeroForOne & 0xFF));
    }
    
    /**
     * @notice Verifies updateGrowthPortions input parsing.
     */
    function checkUpdateGrowthPortions(uint256 poolId) external pure {
        readUpdateGrowthPortionsInput();
        
        uint256 memPoolId;
        assembly { memPoolId := mload(_poolId_) }
        assert(memPoolId == poolId);
    }

    /**
     * @notice Verifies donate input parsing.
     */
    function checkDonate(uint256 poolId, uint256 shares, bytes calldata /* hookData */) external view {
        readDonateInput();
        
        uint256 memPoolId;
        assembly { memPoolId := mload(_poolId_) }
        assert(memPoolId == poolId);

        int256 memShares;
        assembly { memShares := mload(_shares_) }
        assert(uint256(memShares) == shares);
    }
}
