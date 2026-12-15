// SPDX-License-Identifier: MIT
pragma solidity >=0.8.17 <0.10.0;

contract PayEther {
    function payMe() public payable {}

    function dontPayMe() public {}
}
