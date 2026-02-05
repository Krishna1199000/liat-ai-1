# NoFeeSwap Core: Memory Safety Fuzzing

This repository contains a specialized fuzz testing suite for the NoFeeSwap `PriceLibrary`, a core component of the AMM protocol. The focus of this submission is **Assertion-Mode Fuzzing** using Echidna to verify memory safety and correct mathematical operations.

## Objective

The goal of this test suite is to verify the integrity of low-level memory operations in `Price.sol`, specifically usage of the `Yul` `mstore`, `mload`, and `mcopy` (Cancun) instructions. The tests rely on a **Memory Canary** strategy to detect illegal memory overlaps or out-of-bounds writes.

## Repository Structure

- `contracts/utilities/`: Core library logic (`Price.sol`, `X59.sol`, etc.).
- `contracts/tests/PriceEchidnaTest.sol`: The fuzzing contract.
- `echidna.yaml`: Echidna configuration.
- `hardhat.config.js`: Compilation settings.

## Test Strategy

We utilize **Assertion Mode** (via `echidna_testMsgSender` etc. is NOT used). Instead, public functions in `PriceEchidnaTest` accept raw fuzz inputs which are converted to valid types (`X59`, `X216`).

### Memory Canary Pattern
We surround the target memory buffer with "Canary" bytes (`0xbd`). After the library performs memory operations, we verify that:
1. The Canary bytes are intact (proving no out-of-bounds writes).
2. The logic retrieves the correct values from the manually recovered pointers.

This ensures that the custom memory layout management in `PriceLibrary` is robust against arbitrary inputs.

## Setup & Execution

### Prerequisites
- Docker (recommended)
- `trailofbits/eth-security-toolbox` image

### Running the Fuzz Tests

1. **Start the Docker Container:**
   ```bash
   docker run -it -v ${PWD}:/src trailofbits/eth-security-toolbox
   ```

2. **Fix Solc (Container Specific):**
   The standard container uses a shim that requires network access. We overwrite it with the offline binary:
   ```bash
   cp /root/.solc-select/artifacts/solc-0.8.28/solc-0.8.28 /root/.crytic/bin/solc
   ```

3. **Execute Echidna:**
   ```bash
   cd /src
   echidna contracts/tests/PriceEchidnaTest.sol \
       --contract PriceEchidnaTest \
       --config echidna.yaml \
       --test-limit 50000
   ```

### Expected Output

Echidna will generate random inputs for `logRaw`, `seed`, etc. You should see the campaign start and potentially fail if the **Bug Toggle** is triggered.

> **Note on Bug Injection:** The test contract contains a conditional logic to simulate a bug when `seed % 17 == 0`. This is intentional to demonstrate that the fuzzer can detect assertion failures.

```solidity
if (bugEnabled && (uint256(seed) % 17 == 0)) {
    expectedSqrt = X216.wrap(X216.unwrap(expectedSqrt) + 1);
}
```

To run a pure "bug-free" campaign, verify `bugEnabled` defaults to `false` or calls `setBugEnabled(false)`.

## Versions

- **Solidity:** 0.8.28 (Required for `mcopy`)
- **Echidna:** 2.2.x
- **EVM:** Cancun