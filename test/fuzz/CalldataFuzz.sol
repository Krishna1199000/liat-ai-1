// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./CalldataWrapper.sol";
import "../../contracts/utilities/Tag.sol";
import "../../contracts/utilities/X47.sol";
import "../../contracts/utilities/X59.sol";

/**
 * @title CalldataFuzz
 * @notice Property-based fuzzing campaign for the NoFeeSwap Calldata parsing utility.
 * @dev All properties are implemented using zero-argument functions fueled by randomized state variables.
 */
contract CalldataEchidnaTest {
    CalldataWrapper private immutable wrapper;

    // --- Fuzz Input Vectors ---
    uint256 public unsaltedPoolIdFuzz;
    uint256 public tag0RawFuzz;
    uint256 public tag1RawFuzz;
    uint48 public pgpRawFuzz;
    uint256[] public kernelCompactArrayFuzz;
    uint256[] public curveArrayFuzz;
    bytes public hookDataFuzz;

    uint256 public poolIdFuzz;
    int128 public sharesRawFuzz;
    uint256 public minLogFuzz;
    uint256 public maxLogFuzz;
    uint256 public z4oFuzz;

    constructor() {
        wrapper = new CalldataWrapper();
    }

    // --- Internal Helpers ---

    function _constrainPoolId(uint256 raw) internal view returns (uint256) {
        // Bits 180-187 must be a signed int strictly between -90 and 90
        int8 logOff = int8(int16(uint16(tag0RawFuzz) % 179) - 89);
        return (raw & ~(uint256(0xFF) << 180)) | (uint256(uint8(logOff)) << 180);
    }
    function fuzz_everything() public {
        // 1. Initialize
        {
            uint256 uId = _constrainPoolId(unsaltedPoolIdFuzz % (1 << 160)); 
            if (uId != 0) {
                uint256 t0 = tag0RawFuzz;
                uint256 t1 = tag1RawFuzz;
                if (t0 > t1) (t0, t1) = (t1, t0);
                if (t0 == t1) { if (t1 == type(uint256).max) t0--; else t1++; }
                X47 pgp = X47.wrap(pgpRawFuzz % (uint48(1 << 47) + 1));
                uint256[] memory kernels = kernelCompactArrayFuzz;
                if (kernels.length == 0) { kernels = new uint256[](1); kernels[0] = 0; }
                uint256[] memory curves = curveArrayFuzz;
                if (curves.length == 0) { curves = new uint256[](1); curves[0] = 0; }

                wrapper.checkInitialize(uId, Tag.wrap(t0), Tag.wrap(t1), pgp, kernels, curves, hookDataFuzz);
            }
        }

        // 2. Modify Position
        {
            uint256 pId = _constrainPoolId(poolIdFuzz == 0 ? 1 : poolIdFuzz);
            X59 logOff = getLogOffsetFromPoolId(pId);
            X59 shift = logOff - X59.wrap(16 << 59);
            X59 logMin = shift + X59.wrap(int256((minLogFuzz % (16 << 59)) + 1));
            X59 logMax = shift + X59.wrap(int256((maxLogFuzz % (16 << 59)) + (16 << 59)));
            int256 shares = int256(sharesRawFuzz);
            if (shares == 0) shares = 1;

            wrapper.checkModifyPosition(pId, logMin, logMax, shares, hookDataFuzz);
        }

        // 3. Swap
        {
            uint256 pId = _constrainPoolId(poolIdFuzz == 0 ? 1 : poolIdFuzz);
            X59 limit = X59.wrap(int256(minLogFuzz % uint256(type(int256).max)));
            int256 amount = int256(sharesRawFuzz);
            if (amount == 0) amount = 1;

            // Packed zeroForOne: crossThreshold (high 128) | zeroForOne (low 128)
            uint256 crossThreshold = minLogFuzz % (1 << 127); 
            uint256 z4o = z4oFuzz % 3;
            uint256 packedZ4O = (crossThreshold << 128) | z4o;

            wrapper.checkSwap(pId, amount, limit, packedZ4O, hookDataFuzz);
        }

        // 4. Update Growth Portions
        {
            uint256 pId = _constrainPoolId(poolIdFuzz == 0 ? 1 : poolIdFuzz);
            wrapper.checkUpdateGrowthPortions(pId);
        }

        // 5. Donate
        {
            uint256 pId = _constrainPoolId(poolIdFuzz == 0 ? 1 : poolIdFuzz);
            uint256 shares = uint256(uint128(int128(sharesRawFuzz == 0 ? int128(1) : sharesRawFuzz)));
            wrapper.checkDonate(pId, shares, hookDataFuzz);
        }
    }
}
