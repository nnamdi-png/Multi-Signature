# Multi-Signature Wallet Contract

A secure m-of-n multi-signature wallet for collective fund management with timelock enforcement.

## Features

- **Configurable Approval Threshold**: m-of-n signature requirements
- **Timelock Protection**: Enforces block-height based delay before execution
- **Replay Protection**: Nonce tracking prevents transaction replay
- **Double-Approval Prevention**: Each signer can only approve once per proposal
- **Signer Management**: Up to 10 signatories with duplicate prevention

## Contract Functions

### `initialize-wallet`
Set up wallet with signatories and approval threshold.

**Parameters:**
- `initial-signers`: List of signer principals (max 10)
- `threshold`: Required approvals to execute (m-of-n)

**Returns:** `(ok true)` or error code

### `propose-transaction`
Create a transaction proposal (signer-only).

**Parameters:**
- `recipient`: Destination principal
- `amount`: Transfer amount

**Returns:** Proposal ID or error code

### `approve-proposal`
Approve a pending proposal (signer-only).

**Parameters:**
- `proposal-id`: ID of proposal to approve

**Returns:** `(ok true)` or error code

### `execute-proposal`
Execute a proposal after timelock and threshold met.

**Parameters:**
- `proposal-id`: ID of proposal to execute

**Returns:** `(ok true)` or error code

## Security Features

1. **Signature Validation**: All callers must be registered signers
2. **Timelock Enforcement**: Configurable block-height delay before execution
3. **Nonce Tracking**: Each executed transaction increments nonce
4. **Replay Protection**: Nonce prevents transaction replaying
5. **Double-Approval Prevention**: Signers cannot approve same proposal twice
6. **State Validation**: All state checked before modifications

## Testing

```bash
clarinet test
```

## License

MIT
