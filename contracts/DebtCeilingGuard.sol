// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title DebtCeilingGuard
/// @notice Enforces one global debt ceiling shared by every borrower.
/// @dev Self-contained: no imports, no external dependencies, solc >=0.8.20.
interface IDebtCeiling {
    /// @notice Opens new debt for the caller, bounded by the global ceiling.
    /// @param amount Debt units to draw.
    function borrow(uint256 amount) external;

    /// @notice Returns the current global ceiling.
    /// @return The maximum total debt the system allows.
    function ceiling() external view returns (uint256);
}

/// @notice Fixed-point helpers for utilization math.
library FixedPoint {
    /// @notice One unit in WAD precision.
    uint256 internal constant WAD = 1e18;

    /// @notice One hundred percent in basis points.
    uint256 internal constant BPS = 10_000;

    /// @notice Multiplies two WAD-scaled values and truncates.
    function mulWad(uint256 a, uint256 b) internal pure returns (uint256) {
        return (a * b) / WAD;
    }

    /// @notice Returns the smaller of two values.
    function min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

/// @title DebtCeilingGuard
/// @notice Per-borrower debt ledger with a single hard global cap.
contract DebtCeilingGuard is IDebtCeiling {
    using FixedPoint for uint256;

    /// @notice Emitted when a borrower draws debt.
    event Borrowed(address indexed borrower, uint256 amount, uint256 totalDebt);

    /// @notice Emitted when a borrower repays debt.
    event Repaid(address indexed borrower, uint256 amount, uint256 totalDebt);

    /// @notice Emitted when the owner moves the global ceiling.
    event CeilingUpdated(uint256 previousCeiling, uint256 newCeiling);

    /// @notice Emitted when a borrower is allowlisted or removed.
    event BorrowerStatusChanged(address indexed borrower, bool allowed);

    /// @notice Emitted when the guard is paused or resumed.
    event PauseChanged(bool paused);

    /// @notice Thrown for zero-valued amounts.
    error ZeroAmount();

    /// @notice Thrown when a draw would break the global ceiling.
    error CeilingExceeded(uint256 requested, uint256 available);

    /// @notice Thrown when the caller is not allowlisted.
    error NotBorrower(address caller);

    /// @notice Thrown when a non-owner calls an admin entry point.
    error Unauthorized(address caller);

    /// @notice Thrown when repayment exceeds the caller's debt.
    error RepayTooLarge(uint256 requested, uint256 outstanding);

    /// @notice Thrown when a ceiling update is zero.
    error InvalidCeiling();

    /// @notice Thrown when a ceiling update would strand existing debt.
    error CeilingTooLow(uint256 proposed, uint256 totalDebt);

    /// @notice Thrown when the guard is paused.
    error GuardPaused();

    /// @notice Thrown when a state change is a no-op.
    error NoChange();

    /// @notice Thrown for the zero address.
    error ZeroAddress();

    /// @notice Account allowed to move the ceiling and manage borrowers.
    address public immutable owner;

    /// @notice Current debt across all borrowers.
    uint256 public totalDebt;

    /// @notice Whether borrowing and repaying are halted.
    bool public paused;

    uint256 private _ceiling;
    mapping(address => uint256) private _debt;
    mapping(address => bool) private _allowed;
    address[] private _borrowers;

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized(msg.sender);
        _;
    }

    modifier whenActive() {
        if (paused) revert GuardPaused();
        _;
    }

    /// @param initialCeiling Starting global ceiling in debt units.
    constructor(uint256 initialCeiling) {
        if (initialCeiling == 0) revert InvalidCeiling();
        owner = msg.sender;
        _ceiling = initialCeiling;
        emit CeilingUpdated(0, initialCeiling);
    }

    /// @inheritdoc IDebtCeiling
    function ceiling() external view override returns (uint256) {
        return _ceiling;
    }

    /// @notice Headroom left before the ceiling is reached.
    function available() public view returns (uint256) {
        return _ceiling > totalDebt ? _ceiling - totalDebt : 0;
    }

    /// @notice Outstanding debt for a single account.
    function debtOf(address account) external view returns (uint256) {
        return _debt[account];
    }

    /// @notice Whether an account may currently borrow.
    function isBorrower(address account) external view returns (bool) {
        return _allowed[account];
    }

    /// @notice Number of allowlisted borrowers.
    function borrowerCount() external view returns (uint256) {
        return _borrowers.length;
    }

    /// @notice Total debt expressed in basis points of the ceiling.
    function utilizationBps() external view returns (uint256) {
        if (_ceiling == 0) return 0;
        return (totalDebt * FixedPoint.BPS) / _ceiling;
    }

    /// @notice Simulates a draw without changing state.
    /// @return ok Whether the draw would succeed.
    /// @return headroom Headroom available at call time.
    function previewBorrow(address account, uint256 amount)
        external
        view
        returns (bool ok, uint256 headroom)
    {
        headroom = available();
        ok = _allowed[account] && amount > 0 && amount <= headroom && !paused;
    }

    /// @notice Debt for many accounts in one call.
    function batchDebtOf(address[] calldata accounts)
        external
        view
        returns (uint256[] memory balances)
    {
        balances = new uint256[](accounts.length);
        for (uint256 i = 0; i < accounts.length; i++) {
            balances[i] = _debt[accounts[i]];
        }
    }

    /// @inheritdoc IDebtCeiling
    function borrow(uint256 amount) external override whenActive {
        if (amount == 0) revert ZeroAmount();
        if (!_allowed[msg.sender]) revert NotBorrower(msg.sender);
        uint256 headroom = available();
        if (amount > headroom) revert CeilingExceeded(amount, headroom);
        _debt[msg.sender] += amount;
        totalDebt += amount;
        emit Borrowed(msg.sender, amount, totalDebt);
    }

    /// @notice Repays caller debt, freeing global headroom.
    function repay(uint256 amount) external whenActive {
        if (amount == 0) revert ZeroAmount();
        uint256 outstanding = _debt[msg.sender];
        if (amount > outstanding) revert RepayTooLarge(amount, outstanding);
        unchecked {
            _debt[msg.sender] = outstanding - amount;
        }
        totalDebt -= amount;
        emit Repaid(msg.sender, amount, totalDebt);
    }

    /// @notice Moves the global ceiling without stranding live debt.
    function setCeiling(uint256 newCeiling) external onlyOwner {
        if (newCeiling == 0) revert InvalidCeiling();
        if (newCeiling < totalDebt) revert CeilingTooLow(newCeiling, totalDebt);
        uint256 previous = _ceiling;
        _ceiling = newCeiling;
        emit CeilingUpdated(previous, newCeiling);
    }

    /// @notice Adds or removes one borrower.
    function setBorrower(address account, bool allowed) external onlyOwner {
        _setBorrower(account, allowed);
    }

    /// @notice Adds or removes many borrowers in one transaction.
    function setBorrowers(address[] calldata accounts, bool allowed)
        external
        onlyOwner
    {
        for (uint256 i = 0; i < accounts.length; i++) {
            _setBorrower(accounts[i], allowed);
        }
    }

    /// @notice Halts or resumes borrowing and repayment.
    function setPaused(bool value) external onlyOwner {
        if (paused == value) revert NoChange();
        paused = value;
        emit PauseChanged(value);
    }

    /// @dev Shared allowlist mutation with swap-and-pop removal.
    function _setBorrower(address account, bool allowed) private {
        if (account == address(0)) revert ZeroAddress();
        if (_allowed[account] == allowed) revert NoChange();
        _allowed[account] = allowed;
        if (allowed) {
            _borrowers.push(account);
        } else {
            uint256 last = _borrowers.length - 1;
            for (uint256 i = 0; i <= last; i++) {
                if (_borrowers[i] == account) {
                    _borrowers[i] = _borrowers[last];
                    _borrowers.pop();
                    break;
                }
            }
        }
        emit BorrowerStatusChanged(account, allowed);
    }
}
