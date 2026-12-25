// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// Holds BNB. Free by day, limited by night. Not audited, testnet only.
contract BouncerVault {
    address public immutable owner;
    address public immutable friend;
    uint256 public immutable nightStart; // seconds after 00:00 UTC
    uint256 public immutable nightEnd;

    uint256 private baseLimit;
    uint256 private raisedLimit;
    uint256 public raiseAt; // 0 = no raise waiting

    mapping(uint256 => uint256) public spent; // night number => wei sent

    struct Request { address to; uint256 amount; uint256 expires; }
    Request public request;
    uint256 public requestId;

    event Sent(address indexed to, uint256 amount, bool friendSigned);
    event Asked(uint256 indexed id, address to, uint256 amount);

    error NotOwner();
    error NotFriend();
    error OverLimit(uint256 left);
    error NothingToSign();
    error SendFailed();
    error BadSetup();

    modifier onlyOwner() { if (msg.sender != owner) revert NotOwner(); _; }

    constructor(address _friend, uint256 _limit, uint256 _start, uint256 _end) payable {
        uint256 length = (_end + 1 days - _start) % 1 days;
        if (_start >= 1 days || _end >= 1 days || length == 0 || length > 12 hours) revert BadSetup();
        if (_friend == address(0) || _friend == msg.sender) revert BadSetup();
        (owner, friend, baseLimit, nightStart, nightEnd) = (msg.sender, _friend, _limit, _start, _end);
    }

    receive() external payable {}

    function isNight() public view returns (bool) {
        uint256 t = block.timestamp % 1 days;
        return nightStart < nightEnd ? t >= nightStart && t < nightEnd : t >= nightStart || t < nightEnd;
    }

    /// The counter moves on when a night ends, so one night never gets two budgets.
    function nightNumber() public view returns (uint256) {
        return (block.timestamp - nightEnd) / 1 days;
    }

    function limit() public view returns (uint256) {
        return raiseAt != 0 && block.timestamp >= raiseAt ? raisedLimit : baseLimit;
    }

    /// Stricter works now. Looser works in 24 hours.
    function setLimit(uint256 next) external onlyOwner {
        uint256 current = limit();
        if (next <= current) (baseLimit, raiseAt) = (next, 0);
        else (baseLimit, raisedLimit, raiseAt) = (current, next, block.timestamp + 24 hours);
    }

    function send(address to, uint256 amount) external onlyOwner {
        if (isNight()) {
            uint256 n = nightNumber();
            uint256 left = limit() > spent[n] ? limit() - spent[n] : 0;
            if (amount > left) revert OverLimit(left);
            spent[n] += amount;
        }
        _pay(to, amount, false);
    }

    /// Ask for more than the limit. A new request replaces the old one.
    function ask(address to, uint256 amount) external onlyOwner returns (uint256 id) {
        id = ++requestId;
        request = Request(to, amount, block.timestamp + 12 hours);
        emit Asked(id, to, amount);
    }

    /// The friend signs one exact request, once.
    function sign(uint256 id) external {
        if (msg.sender != friend) revert NotFriend();
        Request memory r = request;
        if (id != requestId || r.to == address(0) || block.timestamp > r.expires) revert NothingToSign();
        delete request;
        _pay(r.to, r.amount, true);
    }

    function _pay(address to, uint256 amount, bool friendSigned) private {
        emit Sent(to, amount, friendSigned);
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert SendFailed();
    }
}
