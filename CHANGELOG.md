# Changelog

## 1.0.2 (2026-12-19)

### Breaking Changes

- `Ethers.TypedData` no longer accepts `0x`-hex strings for `uintN`/`intN` values or the domain `chain_id`
- `Ethers.TypedData` treats `bytes`/`bytesN` values and the domain `salt` as raw binaries and never hex-decodes them; `bytesN` values must be exactly N bytes
- `Ethers.TypedData` accepts only `0x`-hex strings for `address` values and the domain `verifying_contract`

### Bug Fixes

- `Ethers.TypedData` hashes decimal string values as the numbers they denote, and `new/1` rejects invalid or out-of-range integers ([GHSA-g6rh-m2c7-cxjq](https://github.com/ExWeb3/elixir_ethers/security/advisories/GHSA-g6rh-m2c7-cxjq))
- `Ethers.TypedData` hashes the minimum value of `intN` types instead of raising
- `Ethers.TypedData.new/1` returns an error for malformed type strings and unsupported integer widths

## 1.0.1 (2026-12-19)

### Bug Fixes

- `Ethers.Siwe.validate/2` and `Ethers.Siwe.verify/3` reject a `nil` `:domain`, `:scheme`, `:nonce` or `:address` instead of skipping the check ([GHSA-638g-r4mp-5grm](https://github.com/ExWeb3/elixir_ethers/security/advisories/GHSA-638g-r4mp-5grm))

## 1.0.0 (2026-11-23)

### Breaking Changes

- Require Elixir 1.18 or later
- Remove deprecated `Ethers.send/2`, `Ethers.send!/2` and the `:send` action of `Ethers.batch/2`
- Remove deprecated `Ethers.Utils.maybe_add_gas_limit/2` and `Ethers.Transaction.calculate_y_parity_or_v/2`
- Remove the `SKIP_EX_KECCAK` environment variable
- Fetched transactions hold `access_list` and `blob_versioned_hashes` as binaries instead of raw RPC values
- `Ethers.Transaction.to_rpc_map/1` emits access lists as `{address, storageKeys}` objects
- `Ethers.Transaction.to_rpc_map/1` emits EIP-7702 authorization `r` and `s` as quantities
- `Ethers.Transaction.to_rpc_map/1` raises `ArgumentError` for unsupported values
- Transaction `new/1` returns `{:error, :missing_<field>}` for missing required fields instead of raising
- Stricter transaction `new/1` validation (`to`, access lists, blob versioned hashes, EIP-7702 authorizations)
- `Ethers.Transaction.Signed.from_address/1` now returns `{:ok, address}`
- `Ethers.Transaction.decode/1` returns `{:error, reason}` instead of raising on malformed input
- Unsigned EIP-155 legacy transactions decode as `%Legacy{}` instead of `%Signed{}`
- All returned addresses are EIP-55 checksummed, including `Ethers.Event` `address` and `Ethers.deployed_address/2`
- `Ethers.get_transaction_receipt/2` returns an `Ethers.Receipt` struct instead of the raw RPC map
- `Ethers.Transaction.from_rpc_map/1` and `Ethers.get_transaction/2` return `Ethers.Transaction.Unknown` for unregistered transaction types instead of `{:error, :unsupported_type}`
- `Ethers.Transaction.decode/1` returns `Ethers.Transaction.Unknown` for unregistered transaction types instead of `{:error, :unsupported_transaction_type}`

### Enhancements

- Add `Ethers.config/1` (`eth_config`, [EIP-7910](https://eips.ethereum.org/EIPS/eip-7910)) returning `Ethers.ForkConfig` structs
- Update dependencies
- Allow `idna` 8.x
- Add `Ethers.get_code/2` (`eth_getCode`)
- Add `Ethers.get_delegation/2` and `Ethers.Authorization.parse_delegation/1` to inspect EIP-7702 delegations
- Warn about gas limits above the [EIP-7825](https://eips.ethereum.org/EIPS/eip-7825) cap, enforce a cap with `:max_transaction_gas`
- Add `Ethers.Receipt` struct with decoded transaction receipt fields
- Add `Ethers.Receipt.decode_logs/2` to decode receipt logs with event filters
- Add `Ethers.Event.eth_transfer_log?/1` and `Ethers.Event.system_address/0` to identify [EIP-7708](https://eips.ethereum.org/EIPS/eip-7708) ETH transfer logs
- Document that `Transfer` event filters also match EIP-7708 ETH transfer logs
- Add `Ethers.Transaction.Unknown` for unregistered transaction types like OP-stack deposit transactions
- Restructure the documentation into a shorter README, topic guides, a cheatsheet and a Livebook tour
- Add `usage-rules.md` for coding agents and ship the guides in the package
- Document the `Ethers.RpcClient.Adapter` behaviour for custom RPC clients

### Bug Fixes

- Fix re-encoding and hashing of fetched transactions with access lists
- Fix access lists in JSON-RPC params being rejected by geth
- Support signed transactions in `Ethers.Transaction.to_rpc_map/1`
- Support pre-EIP-155 legacy transactions without `chain_id`
- Fix `access_list` and `blob_versioned_hashes` typespecs of typed transactions
- Fix transaction docs (supported types and options of `Ethers.send_transaction/2`, EIP-4844 limitations)
- Fix sender recovery for signatures with leading zero bytes in `r` or `s`
- Fix `Ethers.Transaction.Signed.from_address/1` raising on out-of-range recovery ids
- Fix `:deployed_address` in `Ethers.batch/2`
- Compare the `:signer_opts` `from` address with the transaction `from` case-insensitively
- Fix the `http_options` timeout example in the configuration guide
- Fix `:get_balance` requests in `Ethers.batch/2`
- Fix the `:get_transaction_receipt` action of `Ethers.batch/2`

## 0.8.0 (2026-07-29)

### Enhancements

- Add [EIP-7702](https://eips.ethereum.org/EIPS/eip-7702) set-code transaction support (type 4)
- Add `Ethers.fee_history/4` (`eth_feeHistory`) with decoded integer quantities, also usable
  in `Ethers.batch/2` via `{:fee_history, [block_count, newest_block, reward_percentiles]}`
- Add `Ethers.estimate_fees/1`: estimate EIP-1559 `max_fee_per_gas` and
  `max_priority_fee_per_gas` from recent blocks' priority fees (`:slow`/`:standard`/`:fast`
  speeds or a raw percentile) with `max_fee_per_gas = 2 * next_base_fee + priority_fee`
- Transaction auto-fill now prices EIP-1559 transactions with `Ethers.estimate_fees/1`
  instead of overpaying with a margin over `eth_gasPrice`, falling back to the legacy
  behaviour on RPC clients without `eth_feeHistory` support
- Add state override support to `Ethers.call/2` and `Ethers.estimate_gas/2` via the new
  `:state_overrides` option: simulate calls against spoofed balances/nonces, injected
  contract code or rewritten storage slots (see `Ethers.StateOverride`)
- Add `Ethers.create_access_list/2` (`eth_createAccessList`): generate the
  [EIP-2930](https://eips.ethereum.org/EIPS/eip-2930) access list a transaction would touch,
  in a format that plugs directly back into the `:access_list` transaction override

## 0.7.0 (2026-07-20)

### Enhancements

- Add combined event filters: fetch multiple events (OR semantics) in a single `eth_getLogs`
  request with `Ethers.EventFilter.combine/1`, or all events of a contract by passing its
  EventFilters module (e.g. `Ethers.get_logs(MyContract.EventFilters, address: "0x...")`) —
  the resulting `Ethers.CombinedEventFilter` works with `Ethers.get_logs/2` and
  `Ethers.batch/2` and decodes each fetched log with its matching event selector
- Add [EIP-191](https://eips.ethereum.org/EIPS/eip-191) personal message support: hash, recover
  and verify messages with `Ethers.PersonalMessage`, and sign them via `Ethers.personal_sign/2`
  with the `Ethers.Signer.Local` and `Ethers.Signer.JsonRPC` signers through the new optional
  `personal_sign/2` signer callback (named after the RPC method it mirrors)
- Add universal signature verification with `Ethers.Signature`: verify any signature —
  EOA (`ecrecover`), smart-contract wallets ([ERC-1271](https://eips.ethereum.org/EIPS/eip-1271))
  and counterfactual, not-yet-deployed wallets ([ERC-6492](https://eips.ethereum.org/EIPS/eip-6492))
  against a digest, an EIP-191 personal message or EIP-712 typed data with
  `Ethers.Signature.verify_hash/4`, `verify_message/4` and `verify_typed_data/4`
- Add Sign-In with Ethereum ([EIP-4361](https://eips.ethereum.org/EIPS/eip-4361)) support with
  `Ethers.Siwe`: build (`new/1`), render (`to_message/1`), parse (`parse/1`) and validate
  (`validate/2`) SIWE messages, generate session nonces (`generate_nonce/0`), and verify a
  message and its signature end-to-end with `Ethers.Siwe.verify/3` — smart-contract wallets
  included via the universal signature verification above
- Add [EIP-712](https://eips.ethereum.org/EIPS/eip-712) typed data support: construct typed
  structured data with `Ethers.TypedData`, hash it (`encode_type`, `type_hash`, `hash_struct`,
  `domain_separator`, `hash`), sign it via `Ethers.sign_typed_data/2` with the `Ethers.Signer.Local`
  and `Ethers.Signer.JsonRPC` (`eth_signTypedData_v4`) signers, and recover/verify the signer with
  `Ethers.TypedData.recover_signer/2` and `Ethers.TypedData.valid_signature?/3`
- Add a struct DSL for EIP-712 typed data: declare typed-data struct types as Elixir modules with
  `use Ethers.TypedData.Schema` and the `typed_schema`/`field` macros, then build an
  `Ethers.TypedData` directly from struct instances via `Ethers.TypedData.new/2` (and `new!/2`)

## 0.6.13 (2026-07-15)

### Enhancements

- Handle elixir 1.20 false positives

## 0.6.12 (2026-04-14)

### Bug Fixes

- Fix indexed dynamic types event decoding (Thanks @ddallaire)
- Fix event filter typespec generation for events with interleaved indexed and non-indexed
  fields (Thanks @ricomateo)

## 0.6.11 (2026-03-08)

### Enhancements

- Relax version requiremnet on `ex_secp256k1`

## 0.6.10 (2025-10-24)

### Breaking Changes

- `Ethers.Utils.human_arg/2` now returns checksummed addresses instead of lowercase addresses for better EIP-55 compliance

### Bug Fixes

- Fix `Ethers.Utils.human_arg/2` incorrectly handling 20-byte binary addresses that start with bytes `0x30` and `0x78` (which represent the string "0x")

## 0.6.9 (2025-10-16)

### Bug Fixes

- Fix decoding of `input` values from RPC results
- Handle the case when the RPC result does not have a transaction signature

## 0.6.8 (2025-10-13)

### Enhancements

- Fix compiler warnings in Elixir 1.19-rc2

## v0.6.7 (2025-05-09)

### Bug Fixes

- Return invalid_result error if 0x was given on an call with return types

## v0.6.6 (2025-04-23)

### Bug Fixes

- Remove extra hex decode in ENSIP-10 calldata

## v0.6.5 (2025-04-04)

### Bug Fixes

- Fix typo in signed transaction `type_id/1` protocol implementation

## v0.6.4 (2025-02-02)

### Breaking Changes (Internal)

- `Ethers.TxData` uses hex_decoded values instead of hex encoded ones

### Enhancements

- Update `Ethers` module to RPCfy eth_call request params
- Removed unnecessary hex decode/encodes in requests
- Use `@external_resource` in generated contracts to track ABI changes and recompile if needed. (Thanks @sitch)

## v0.6.3 (2025-01-21)

### Enahncements

- Strict type checking for initializing transaction structs

### Bug Fixes

- Remove hexification of map entries in `Ethers.TxData.to_map/2`

## v0.6.2 (2025-01-10)

### Enhancements

- Support [EIP-1191](https://eips.ethereum.org/EIPS/eip-1191): Add chain id to mixed-case checksum address encoding
- Add [EIP-4844](https://eips.ethereum.org/EIPS/eip-4844) transaction support
- Add [EIP-2930](https://eips.ethereum.org/EIPS/eip-2930) transaction support
- Add `Ethers.blob_base_fee/1` to calculate blob fee per gas
- Make default gas and fee margin configurable

### Bug Fixes

- Fix encoding of transactions without any input data
- Encode `access_list` and `blob_versioned_hashed` correctly in RPC transaction requests

## v0.6.1 (2025-01-02)

### Bug Fixes

- Remove leading zeros from signature r and s values
- Support hex decoded raw transaction in `Ethers.Transaction.decode/1`

## v0.6.0 (2025-01-01)

### Breaking Changes

- Removed `Ethers.Transaction` struct and replaced with separate EIP-1559 and Legacy transaction structs for improved type safety
- Deprecated `Ethers.Transaction.from_map/1` - use `Ethers.Transaction.from_rpc_map/1` instead for RPC response parsing
- Deprecated `Ethers.Utils.maybe_add_gas_limit/2` - gas limits should now be set explicitly
- Changed input format requirements: All inputs to `Ethers` functions must use native types (e.g., integers) instead of hex strings encoded values
- Removed auto-gas estimation from send_transaction calls
- `tx_type` option in transaction overrides has been replaced with `type`, now requiring explicit struct modules (e.g. `Ethers.Transaction.Eip1559`, `Ethers.Transaction.Legacy`)
- Moved `Ethers.Transaction.calculate_y_parity_or_v/1` to `Ethers.Transaction.Signed` module
- Deprecate `Ethers.send/2` in favor of `Ethers.send_transaction/2` for clarity and prevent collision with `Kernel.send/2`.

### New features

- Added **EIP-3668 CCIP-Read** support via `Ethers.CcipRead` module for off-chain data resolution
- Extended NameService to handle off-chain and cross-chain name resolution using CCIP-Read protocol
- Introduced `Ethers.Transaction.Protocol` behaviour for improved transaction handling
- Added dedicated _EIP-1559_ and _Legacy_ transaction struct types with validation
- New address utilities: `Ethers.Utils.decode_address/1` and `Ethers.Utils.encode_address/1`
- Added `Transaction.decode/1` to decode raw transactions

### Enhancements

- Improved error handling and reporting in `Ethers.deploy/2`
- Enhanced NameService with ENSIP-10 wildcard resolution support
- Use checksum addresses when decoding transactions
- Add bang versions of `Ethers` top module functions which were missing

## v0.5.5 (2024-12-03)

### Enhancements

- Add `from_block` and `to_block` options to `Ethers.get_logs/2`
- Add RPC adapter behaviour and proxy for Ethereumex.HttpClient
- Move and export abi decode functionality to `Ethers.TxData` module
- Export `Ethers.TxData.to_map/2` in docs
- Add `Ethers.Event.find_and_decode/2` function

## v0.5.4 (2024-10-22)

### Bug fixes

- Handle `nil` values when decoding transaction values for RLP encoding

## v0.5.3 (2024-10-14)

### Enhancements

- Make event filter arguments optional in typespecs

## v0.5.2 (2024-08-08)

### Bug fixes

- Handle `{:ok, nil}` from RPC get block by number request

### Enhancements

- Enable raw use of `Ethers.call/2` (usage without function selector)
- Add optional backoff to `Ethers.Utils.date_to_block_number/3`

## v0.5.1 (2024-08-02)

### Enhancements

- Mark `ex_keccak` as optional using SKIP_EX_KECCAK environment variable

## v0.5.0 (2024-05-29)

### Breaking Changes

- Rename `NotERC165CompatibleError` to `Errors.NotERC165CompatibleError`

### Bug fixes

- Handle unexpected errors in ExecutionError exceptions

## v0.4.5 (2024-04-27)

### Enhancements

- Add `Ethers.NameService.reverse_resolve/2` to reverse resolve addresses to domains

## v0.4.4 (2024-04-17)

### Enhancements

- Add ERC-165 contract and behaviour
- Add `skip_docs` option for contract module doc and typespec generation
- Allow skipping checksum address in `Ethers.Utils.public_key_to_address/2`

## v0.4.3 (2024-04-05)

### Bug fixes

- Fix `Ethers.Multicall` typespecs

## v0.4.2 (2024-04-04)

### Enhancements

- Support sending raw transactions using `Ethers.send/2`
- Add `Ethers.get_transaction_count/2`

## v0.4.1 (2024-04-02)

### Enhancements

- Add support of getting current `max_priority_fee_per_gas`
- Use latest `max_priority_fee_per_gas` from the chain as default value in transactions

## v0.4.0 (2024-03-11)

### Breaking Changes

- Custom errors will be returned as error structs instead of raw RPC response
- Updated ERC20, ERC721 and ERC1155 ABIs to Openzeppelin 5.x

### Enhancements

- Generate error structs from ABI and decode custom errors when error data is available
- Use JsonRPC signer as a default signer in `Ethers.sign_transaction/2`

## v0.3.1 (2024-03-05)

### Bug fixes

- Fix trimmed zeros in transaction encoder with unified hex encoding for transaction

## v0.3.0 (2024-02-05)

### Breaking Changes

- Removed `signature_v`, `signature_recovery_id` and `signature_y_parity` from `Ethers.Transaction`
  struct and introduce new `signature_v_or_y_parity` value
- Update `ex_abi` to 0.7.0 with new `method_id` logic for event selectors and use its value

### Enhancements

- Cleanup implementation of Transaction encoders and value decoder

## v0.2.3 (2024-01-29)

### New features

- Add `Ethers.get_transaction_receipt/2` function to query native chain transaction receipt by transaction hash.

### Enhancements

- Add more metadata to `Ethers.Transaction` struct.
- Return `Ethers.Transaction` struct in `Ethers.get_transaction/2` function.
- Support `get_transaction` in batch requests.

## v0.2.2 (2024-01-08)

### New features

- Add `Ethers.get_transaction/2` function to query native chain transaction by transaction hash.

## v0.2.1 (2024-01-04)

### New features

- Add `Ethers.get_balance/2` function to query native chain balance of accounts.

### Bug fixes

- Encode integers to hex even when they are part of params

## v0.2.0 (2024-01-01)

### New Features

- `Ethers.sign_transaction/2` function
- Signer behaviour
- Local Signer implementation
- JsonRPC Signer implementation
- `Ethers.Transaction` struct and helper functions

## v0.1.3 (2023-12-26)

### Bug fixes

- unsized integer encoding to hex will now raise if given negative numbers.
- `Utils.date_to_block_number/3` going to negative block numbers issue fixed.

## v0.1.2 (2023-12-12)

### Breaking Changes

- `TxData.to_map/2` now returns hex values for all integers.
- `Utils.maybe_add_gas_limit/2` now adds hex gas limit value instead of integer.

## v0.1.1 (2023-11-22)

### Bug fixes

- Multicall: aggregate_3 decoder returns `nil` in case of failure
- Multicall: Feed decoded results through `Utils.human_arg/2`

## v0.1.0 (2023-11-19)

### New Features

- Checksum address utility functions

### Enhancements

- Use zip_reduce for event generators
- Move documentation generators to ContractHelpers
- Display message for empty parameters or return types
- `Ethers.call/2` and `Ethers.get_logs/2` now automatically convert integer block numbers to hex values
- Return structs as a result in generated functions and event filter with Inspection protocols implemented for better development experience
- Support dynamically sized indexed event filters (bytes, strings, arrays and structs)
- `Ethers.call/2` now only returns as a list if the return type is either a solidity array or tuple
- Add return names in documentations and TxData inspection
- Added an interface for `Multicall3` through `Ethers.Contracts.Multicall3`
- Added `Ethers.Multicall` as an abstraction for `Ethers.Contracts.Multicall3`
- Added batching functionality using `Ethers.batch/2`

### Breaking Changes

- The generated contract functions no longer call or send transactions, They will only prepare parameters
  To execute an explicit call to `Ethers.send/2` or `Ethers.call/2` is required
- Events no longer accept `address` overrides. Overriding now happens at `Ethers.get_logs/2`
- Function `Ethers.get_logs/3` is now changed to `Ethers.get_logs/2`
- Generated contract modules and EventFilter modules `default_address/0` function is now renamed to `__default_address__/0` to prevent collision
- Removal of `Ethers.RPC` module
- Remove `Ethers.Types.dynamically_sized_types/0` function
- `Ethers.call/2` response is not always a list
- `Ethers.deploy/4` is now removed and replaced with `Ethers.deploy/2`

### Bug fixes

- Fix event filters with mixed indexed and non-indexed arguments

## v0.0.6 (2023-09-06)

### Enhancements

- Update `dialyxir` dependency to 1.4.0
- Update `ex_doc` to 0.30.6
- Add more function to `Utils` module
- Improve failure return values of deployment functions

### Bug fixes

- Fix RPC options and client override issue
- Do not add `nil` to address when address is not present

## v0.0.5 (2023-08-21)

### Enhancements

- Add ENS (Ethereum name service) contracts and helper functions
- Update `ex_doc` dependency to 0.30.4
- Address `Logger.warn` deprecation

## v0.0.4 (2023-07-14)

### Enhancements

- Update `ex_doc` dependency to 0.30.1
- Update `jason` dependency to 1.4.1

## v0.0.3 (2023-05-29)

### Enhancements

- Improved generative documentation for modules
- Improved gas estimation API
- Add gas limit to sending transactions
- Remove redundant gas estimation function

### Bug fixes

- Fix bitsize check guard to include all available solidity bitsizes

## v0.0.2 (2023-04-24)

### Bug fixes

- Include the priv directory in mix releases

## v0.0.1 (2023-04-24)

First Release
