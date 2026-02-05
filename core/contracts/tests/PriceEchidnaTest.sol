// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {PriceLibrary} from "../utilities/Price.sol";
import {X15, oneX15} from "../utilities/X15.sol";
import {X59, X59Library} from "../utilities/X59.sol";
import {X216, X216Library, oneX216, zeroX216} from "../utilities/X216.sol";

contract PriceEchidnaTest {
    using PriceLibrary for uint256;
    using X59Library for X59;
    using X216Library for X216;

    // --- State & Helpers ---

    bool public bugEnabled;

    function setBugEnabled(bool _enabled) public {
        bugEnabled = _enabled;
    }

    uint256 constant CANARY = 0xbd;

    function _fillMemoryWithCanary(uint256 ptr, uint256 length) internal pure {
        assembly {
            for { let i := 0 } lt(i, length) { i := add(i, 32) } {
                mstore(add(ptr, i), 0xbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbdbd)
            }
        }
    }

    function _checkCanary(uint256 ptr, uint256 startOffset, uint256 length) internal pure {
        uint256 start = ptr + startOffset;
        assembly {
            for { let i := 0 } lt(i, length) { i := add(i, 1) } {
                if iszero(eq(byte(0, mload(add(start, i))), 0xbd)) {
                    revert(0, 0)
                }
            }
        }
    }

    function _toX59Log(uint256 raw) internal pure returns (X59) {
        uint256 val = (raw % (type(uint64).max)) + 1;
        return X59.wrap(int256(val));
    }

    function _toX216(uint256 raw) internal pure returns (X216) {
        uint256 bound = (1 << 216);
        return X216.wrap(int256(raw % bound));
    }

    function _toX15(uint256 raw) internal pure returns (X15) {
        uint256 bound = (1 << 15) + 1; 
        return X15.wrap(raw % bound);
    }

    // ============================================
    // Echidna Tests (Assertion Mode - No Prefix)
    // ============================================

    // Test 1: storePrice with single argument
    function testStorePrice0(uint64 seed, uint256 logRaw) public {
        X59 logPrice = _toX59Log(logRaw);

        uint256 memStart;
        assembly { memStart := mload(0x40) }
        
        uint256 offset = 64 + (uint256(seed) % 200);
        uint256 pointer = memStart + offset;
        uint256 bufferSize = 800;

        _fillMemoryWithCanary(memStart, bufferSize);
        
        PriceLibrary.storePrice(pointer, logPrice);
        
        // Touched area logic for canary checks
        _checkCanary(memStart, 0, offset - 32);
        _checkCanary(pointer + 62, 0, bufferSize - (offset + 62));
        
        // Value checks
        X59 logResult = PriceLibrary.log(pointer);
        X216 sqrtResult = PriceLibrary.sqrt(pointer, false);
        X216 sqrtInverseResult = PriceLibrary.sqrt(pointer, true);
        
        assert(X59.unwrap(logResult) == X59.unwrap(logPrice));
        
        (X216 expectedSqrt, X216 expectedInv) = logPrice.exp();
        
        // Conditional bug injection for fuzz testing
        if (bugEnabled && (uint256(seed) % 17 == 0)) {
           expectedSqrt = X216.wrap(X216.unwrap(expectedSqrt) + 1);
        }

        assert(X216.unwrap(sqrtResult) == X216.unwrap(expectedSqrt));
        assert(X216.unwrap(sqrtInverseResult) == X216.unwrap(expectedInv));
    }
    
    // Test 2: storePrice with 3 arguments
    function testStorePrice3Args(uint64 seed, uint256 logRaw, uint256 sqrtRaw, uint256 sqrtInvRaw) public {
         X59 logPrice = _toX59Log(logRaw);
         X216 sqrtPrice = _toX216(sqrtRaw);
         X216 sqrtInv = _toX216(sqrtInvRaw);
         
         uint256 memStart;
         assembly { memStart := mload(0x40) }
         uint256 offset = 64 + (uint256(seed) % 200);
         uint256 pointer = memStart + offset;
         uint256 bufferSize = 800;
         
         _fillMemoryWithCanary(memStart, bufferSize);
         
         PriceLibrary.storePrice(pointer, logPrice, sqrtPrice, sqrtInv);
         
         _checkCanary(memStart, 0, offset - 32);
         _checkCanary(pointer + 62, 0, bufferSize - (offset + 62));
         
         assert(X59.unwrap(PriceLibrary.log(pointer)) == X59.unwrap(logPrice));
         assert(X216.unwrap(PriceLibrary.sqrt(pointer, false)) == X216.unwrap(sqrtPrice));
         assert(X216.unwrap(PriceLibrary.sqrt(pointer, true)) == X216.unwrap(sqrtInv));
    }
    
    // Test 3: storePrice with 5 arguments (incl. height)
    function testStorePrice5Args(uint64 seed, uint256 heightRaw, uint256 logRaw, uint256 sqrtRaw, uint256 sqrtInvRaw) public {
         X15 height = _toX15(heightRaw);
         X59 logPrice = _toX59Log(logRaw);
         X216 sqrtPrice = _toX216(sqrtRaw);
         X216 sqrtInv = _toX216(sqrtInvRaw);
         
         uint256 memStart;
         assembly { memStart := mload(0x40) }
         uint256 offset = 64 + (uint256(seed) % 200);
         uint256 pointer = memStart + offset;
         uint256 bufferSize = 800;
         
         _fillMemoryWithCanary(memStart, bufferSize);
         
         PriceLibrary.storePrice(pointer, height, logPrice, sqrtPrice, sqrtInv);
         
         // 5 args version touches [ptr-34 ... ptr+62]
         _checkCanary(memStart, 0, offset - 34);
         _checkCanary(pointer + 62, 0, bufferSize - (offset + 62));
         
         assert(X15.unwrap(PriceLibrary.height(pointer)) == X15.unwrap(height));
         assert(X59.unwrap(PriceLibrary.log(pointer)) == X59.unwrap(logPrice));
    }
    
    // Test 4: copyPrice
    function testCopyPrice(uint64 seed, uint256 logRaw, uint256 sqrtRaw, uint256 sqrtInvRaw) public {
        X59 logPrice = _toX59Log(logRaw);
        X216 sqrtPrice = _toX216(sqrtRaw);
        X216 sqrtInv = _toX216(sqrtInvRaw);
        
        uint256 memStart;
        assembly { memStart := mload(0x40) }
        
        uint256 offset1 = 64 + (uint256(seed) % 100);
        uint256 ptr1 = memStart + offset1;
        uint256 offset2 = offset1 + 128 + (uint256(seed) % 100);
        uint256 ptr2 = memStart + offset2;
        
        uint256 bufferSize = 1024;
        _fillMemoryWithCanary(memStart, bufferSize);
        
        PriceLibrary.storePrice(ptr1, logPrice, sqrtPrice, sqrtInv);
        PriceLibrary.copyPrice(ptr2, ptr1);
        
        _checkCanary(memStart, offset1 + 62, offset2 - (offset1 + 62)); // between ptr1 and ptr2
        _checkCanary(ptr2 + 62, 0, bufferSize - (offset2 + 62)); // after ptr2
        
        assert(X59.unwrap(PriceLibrary.log(ptr2)) == X59.unwrap(logPrice));
    }
    
    // Test 5: segment
    function testSegment(uint64 seed, uint256 b0Raw, uint256 b1Raw, uint256 c0Raw, uint256 c1Raw) public {
        X59 b0 = _toX59Log(b0Raw);
        X59 b1 = _toX59Log(b1Raw);
        X15 c0 = _toX15(c0Raw);
        X15 c1 = _toX15(c1Raw);
        
        uint256 memStart;
        assembly { memStart := mload(0x40) }
        uint256 ptr = memStart + 200;
        
        PriceLibrary.storePrice(ptr, c0, b0, zeroX216, zeroX216);
        PriceLibrary.storePrice(ptr + 64, c1, b1, zeroX216, zeroX216);
        
        (X59 rb0, X59 rb1, X15 rc0, X15 rc1) = PriceLibrary.segment(ptr);
        
        assert(X59.unwrap(rb0) == X59.unwrap(b0));
        assert(X59.unwrap(rb1) == X59.unwrap(b1));
        assert(X15.unwrap(rc0) == X15.unwrap(c0));
        assert(X15.unwrap(rc1) == X15.unwrap(c1));
    }
}
