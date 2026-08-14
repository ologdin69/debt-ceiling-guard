// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IDebtCeiling {
    function borrow(uint256 amount) external;
    function ceiling() external view returns (uint256);
}

contract DebtCeilingGuard is IDebtCeiling {
    event Borrowed(address indexed borrower, uint256 amount, uint256 totalDebt);

    error ZeroAmount();
    error CeilingExceeded(uint256 requested, uint256 available);

    address public immutable owner;
    uint256 public totalDebt;

    uint256 private _ceiling;
    mapping(address => uint256) private _debt;

    constructor(uint256 initialCeiling) {
        require(initialCeiling > 0, "ceiling");
        owner = msg.sender;
        _ceiling = initialCeiling;
    }

    function ceiling() external view override returns (uint256) {
        return _ceiling;
    }

    function available() public view returns (uint256) {
        return _ceiling > totalDebt ? _ceiling - totalDebt : 0;
    }

    function debtOf(address account) external view returns (uint256) {
        return _debt[account];
    }

    function borrow(uint256 amount) external override {
        if (amount == 0) revert ZeroAmount();
        uint256 headroom = available();
        if (amount > headroom) revert CeilingExceeded(amount, headroom);
        _debt[msg.sender] += amount;
        totalDebt += amount;
        emit Borrowed(msg.sender, amount, totalDebt);
    }
}
